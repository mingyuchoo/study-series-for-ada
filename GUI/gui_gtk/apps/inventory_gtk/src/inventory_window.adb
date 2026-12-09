with Ada.Strings;
with Ada.Strings.Fixed;
with Gdk.Screen;
with Glib;                   use Glib;
with Glib.Error;
use type Glib.Error.GError;
with Glib.Object;            use Glib.Object;
with Glib.Values;
with Gtk.Box;                use Gtk.Box;
with Gtk.Cell_Renderer_Text; use Gtk.Cell_Renderer_Text;
with Gtk.Css_Provider;       use Gtk.Css_Provider;
with Gtk.Dialog;             use Gtk.Dialog;
with Gtk.Enums;              use Gtk.Enums;
with Gtk.File_Chooser;
with Gtk.File_Chooser_Dialog;
with Gtk.File_Filter;
with Gtk.Main;
with Gtk.Message_Dialog;     use Gtk.Message_Dialog;
with Gtk.Scrolled_Window;    use Gtk.Scrolled_Window;
with Gtk.Separator;          use Gtk.Separator;
with Gtk.Style_Context;
with Gtk.Style_Provider;
with Gtk.Tree_Model;         use Gtk.Tree_Model;
with Gtk.Tree_Selection;     use Gtk.Tree_Selection;
with Gtk.Tree_View_Column;   use Gtk.Tree_View_Column;
with Gtk.Widget;             use Gtk.Widget;
with Inventory_CSV;
with Inventory_Dialog;
with Inventory_Service;      use Inventory_Service;
with Inventory_Types;        use Inventory_Types;

package body Inventory_Window is
   Col_SKU         : constant Gint := 0;
   Col_Name        : constant Gint := 1;
   Col_Category    : constant Gint := 2;
   Col_Quantity    : constant Gint := 3;
   Col_Min_Stock   : constant Gint := 4;
   Col_Price_Text  : constant Gint := 5;
   Col_Price_Num   : constant Gint := 6;
   Col_Total_Text  : constant Gint := 7;
   Col_Total_Num   : constant Gint := 8;
   Col_Status_Text : constant Gint := 9;
   Col_Status_Fg   : constant Gint := 10;
   Col_Status_Wt   : constant Gint := 11;

   function Trim (Text : String) return String
   is (Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both));

   function Format_With_Commas (Value : Long_Long_Integer) return String is
      Raw    : constant String := Trim (Long_Long_Integer'Image (Value));
      Result : Unbounded_String;
      Len    : constant Natural := Raw'Length;
   begin
      for I in Raw'Range loop
         declare
            Remaining : constant Natural := Raw'Last - I + 1;
         begin
            if I > Raw'First and then Remaining mod 3 = 0 and then Len > 3 then
               Append (Result, ',');
            end if;
            Append (Result, Raw (I));
         end;
      end loop;
      return To_String (Result);
   end Format_With_Commas;

   procedure Set_Sort_Number
     (Model  : Gtk_List_Store;
      Iter   : Gtk_Tree_Iter;
      Column : Gint;
      Value  : Long_Long_Integer)
   is
      GVal : Glib.Values.GValue;
   begin
      Glib.Values.Init (GVal, GType_Double);
      Glib.Values.Set_Double (GVal, Gdouble (Value));
      Model.Set_Value (Iter, Column, GVal);
      Glib.Values.Unset (GVal);
   end Set_Sort_Number;

   procedure Apply_App_CSS is
      Provider : Gtk_Css_Provider;
      CSS      : constant String :=
        "window { background-color: #f6f8fa; }"
        & " .toolbar-box { padding: 10px 12px 6px 12px; }"
        & " .filter-box { padding: 4px 12px 10px 12px; }"
        & " .summary-bar { background-color: #eef2f6; padding: 8px 12px; "
        & "   border-top: 1px solid #d0d7de; }"
        & " button.suggested-action { font-weight: bold; }";
      Loaded   : Boolean;
      Error    : aliased Glib.Error.GError := null;
   begin
      Gtk_New (Provider);
      Loaded := Provider.Load_From_Data (CSS, Error'Access);
      if Loaded then
         Gtk.Style_Context.Add_Provider_For_Screen
           (Gdk.Screen.Get_Default,
            +Provider,
            Gtk.Style_Provider.Priority_Application);
      end if;
      if Error /= null then
         Glib.Error.Error_Free (Error);
      end if;
   end Apply_App_CSS;

   procedure Set_Status
     (Win : not null access Inventory_Window_Record'Class; Message : String) is
   begin
      Win.Status_Label.Set_Text (Message);
   end Set_Status;

   function Get_Selected_SKU
     (Win : not null access Inventory_Window_Record'Class;
      SKU : out SKU_String) return Boolean
   is
      Selection : constant Gtk_Tree_Selection := Win.Tree_View.Get_Selection;
      Model     : Gtk_Tree_Model;
      Iter      : Gtk_Tree_Iter;
      Valid     : Boolean;
   begin
      SKU := Empty_SKU;
      Selection.Get_Selected (Model, Iter);
      if Iter = Null_Iter then
         return False;
      end if;

      Make_SKU (Get_String (Model, Iter, Col_SKU), SKU, Valid);
      return Valid;
   end Get_Selected_SKU;

   procedure Update_Action_Sensitivity
     (Win : not null access Inventory_Window_Record'Class)
   is
      Selected_SKU : SKU_String;
      Has_Row      : constant Boolean := Get_Selected_SKU (Win, Selected_SKU);
   begin
      Win.Edit_Button.Set_Sensitive (Has_Row);
      Win.Delete_Button.Set_Sensitive (Has_Row);
      Win.Dec_Button.Set_Sensitive (Has_Row);
      Win.Inc_Button.Set_Sensitive (Has_Row);
   end Update_Action_Sensitivity;

   procedure Select_Row_By_SKU
     (Win : not null access Inventory_Window_Record'Class; Target : SKU_String)
   is
      Iter    : Gtk_Tree_Iter := Win.List_Model.Get_Iter_First;
      Row_SKU : SKU_String;
      Valid   : Boolean;
   begin
      if not Is_Valid_SKU (Target) then
         return;
      end if;

      while Iter /= Null_Iter loop
         Make_SKU (Win.List_Model.Get_String (Iter, Col_SKU), Row_SKU, Valid);
         if Valid and then SKU_Equal (Row_SKU, Target) then
            Win.Tree_View.Get_Selection.Select_Iter (Iter);
            return;
         end if;
         Win.List_Model.Next (Iter);
      end loop;
   end Select_Row_By_SKU;

   procedure Refresh_View
     (Win      : not null access Inventory_Window_Record'Class;
      Keep_SKU : SKU_String := Empty_SKU)
   is
      Query   : constant String := Win.Search_Entry.Get_Text;
      Mode    : constant Filter_Mode :=
        (if Win.Low_Stock_Check.Get_Active then Low_Stock_Only else All_Items);
      Indices : Index_List;
      Matches : Item_Count;
      Iter    : Gtk_Tree_Iter;
      Summary : constant Summary_Record := Compute_Summary (Win.Store);
   begin
      Get_Filtered_Indices (Win.Store, Query, Mode, Indices, Matches);
      Win.List_Model.Clear;

      for I in 1 .. Matches loop
         declare
            Item      : constant Item_Record :=
              Get_At (Win.Store, Indices (I));
            Low       : constant Boolean := Is_Low_Stock (Item);
            Total_Val : constant Line_Value_Type := Line_Value (Item);
         begin
            Win.List_Model.Append (Iter);
            Win.List_Model.Set (Iter, Col_SKU, To_String (Item.SKU));
            Win.List_Model.Set (Iter, Col_Name, To_String (Item.Name));
            Win.List_Model.Set (Iter, Col_Category, To_String (Item.Category));
            Win.List_Model.Set (Iter, Col_Quantity, Gint (Item.Quantity));
            Win.List_Model.Set (Iter, Col_Min_Stock, Gint (Item.Min_Stock));
            Win.List_Model.Set
              (Iter,
               Col_Price_Text,
               Format_With_Commas (Long_Long_Integer (Item.Unit_Price)));
            Set_Sort_Number
              (Win.List_Model,
               Iter,
               Col_Price_Num,
               Long_Long_Integer (Item.Unit_Price));
            Win.List_Model.Set
              (Iter, Col_Total_Text, Format_With_Commas (Total_Val));
            Set_Sort_Number (Win.List_Model, Iter, Col_Total_Num, Total_Val);

            if Low then
               Win.List_Model.Set (Iter, Col_Status_Text, "LOW STOCK");
               Win.List_Model.Set (Iter, Col_Status_Fg, "#c62828");
               Win.List_Model.Set (Iter, Col_Status_Wt, 700);
            else
               Win.List_Model.Set (Iter, Col_Status_Text, "OK");
               Win.List_Model.Set (Iter, Col_Status_Fg, "#2e7d32");
               Win.List_Model.Set (Iter, Col_Status_Wt, 500);
            end if;
         end;
      end loop;

      Select_Row_By_SKU (Win, Keep_SKU);
      Update_Action_Sensitivity (Win);

      Win.Filter_Label.Set_Text
        ("Showing "
         & Trim (Item_Count'Image (Matches))
         & " of "
         & Trim (Item_Count'Image (Count (Win.Store)))
         & " items");

      Win.Summary_Label.Set_Markup
        ("<b>Items:</b> "
         & Trim (Item_Count'Image (Summary.Item_Total))
         & "   |   <b>Total Qty:</b> "
         & Format_With_Commas (Summary.Total_Quantity)
         & "   |   <b>Total Value:</b> "
         & Format_With_Commas (Summary.Total_Value)
         & "   |   <b>Low Stock:</b> "
         & (if Summary.Low_Stock_Count > 0
            then
              "<span foreground='#c62828'><b>"
              & Trim (Item_Count'Image (Summary.Low_Stock_Count))
              & "</b></span>"
            else "<span foreground='#2e7d32'><b>0</b></span>"));
   end Refresh_View;

   procedure Auto_Save
     (Win : not null access Inventory_Window_Record'Class; Action : String)
   is
      Path  : constant String := To_String (Win.Data_Path);
      Saved : Boolean;
   begin
      Inventory_CSV.Save_To_File (Win.Store, Path, Saved);
      if Saved then
         Set_Status (Win, Action & " - saved to " & Path);
      else
         Set_Status (Win, Action & " - warning: failed to save " & Path);
      end if;
   end Auto_Save;

   procedure Show_Error_Dialog
     (Win : not null access Inventory_Window_Record'Class; Message : String)
   is
      Dlg     : Gtk_Message_Dialog;
      Ignored : Gtk_Response_Type;
   begin
      Gtk_New
        (Dialog   => Dlg,
         Parent   => Win,
         Flags    => Modal or Destroy_With_Parent,
         The_Type => Message_Error,
         Buttons  => Buttons_Ok,
         Message  => Message);
      Ignored := Dlg.Run;
      Dlg.Destroy;
   end Show_Error_Dialog;

   function Confirm_Dialog
     (Win : not null access Inventory_Window_Record'Class; Message : String)
      return Boolean
   is
      Dlg      : Gtk_Message_Dialog;
      Response : Gtk_Response_Type;
   begin
      Gtk_New
        (Dialog   => Dlg,
         Parent   => Win,
         Flags    => Modal or Destroy_With_Parent,
         The_Type => Message_Question,
         Buttons  => Buttons_Yes_No,
         Message  => Message);
      Response := Dlg.Run;
      Dlg.Destroy;
      return Response = Gtk_Response_Yes;
   end Confirm_Dialog;

   procedure On_Add_Clicked (Obj : access GObject_Record'Class) is
      Win      : constant Inventory_Window := Inventory_Window (Obj);
      New_Item : Item_Record;
      Accepted : Boolean;
      Status   : Operation_Status;
   begin
      Inventory_Dialog.Run_Item_Dialog
        (Parent       => Gtk_Window (Win),
         Mode         => Inventory_Dialog.Add_Mode,
         Store        => Win.Store,
         Original_SKU => Empty_SKU,
         Initial_Item => Empty_Item,
         Result_Item  => New_Item,
         Accepted     => Accepted);

      if not Accepted then
         return;
      end if;

      Add_Item (Win.Store, New_Item, Status);
      if Status = Ok then
         Refresh_View (Win, Keep_SKU => New_Item.SKU);
         Auto_Save (Win, "Added " & To_String (New_Item.SKU));
      else
         Show_Error_Dialog
           (Win,
            "Could not add item (" & Operation_Status'Image (Status) & ")");
      end if;
   end On_Add_Clicked;

   procedure Edit_Selected_Item
     (Win : not null access Inventory_Window_Record'Class)
   is
      Orig_SKU : SKU_String;
      Idx      : Item_Count;
      Updated  : Item_Record;
      Accepted : Boolean;
      Status   : Operation_Status;
   begin
      if not Get_Selected_SKU (Win, Orig_SKU) then
         return;
      end if;

      Idx := Find_Index (Win.Store, Orig_SKU);
      if Idx = 0 then
         return;
      end if;

      Inventory_Dialog.Run_Item_Dialog
        (Parent       => Gtk_Window (Win),
         Mode         => Inventory_Dialog.Edit_Mode,
         Store        => Win.Store,
         Original_SKU => Orig_SKU,
         Initial_Item => Get_At (Win.Store, Idx),
         Result_Item  => Updated,
         Accepted     => Accepted);

      if not Accepted then
         return;
      end if;

      Update_Item (Win.Store, Orig_SKU, Updated, Status);
      if Status = Ok then
         Refresh_View (Win, Keep_SKU => Updated.SKU);
         Auto_Save (Win, "Updated " & To_String (Updated.SKU));
      else
         Show_Error_Dialog
           (Win,
            "Could not update item (" & Operation_Status'Image (Status) & ")");
      end if;
   end Edit_Selected_Item;

   procedure On_Edit_Clicked (Obj : access GObject_Record'Class) is
   begin
      Edit_Selected_Item (Inventory_Window (Obj));
   end On_Edit_Clicked;

   procedure On_Row_Activated
     (Obj    : access GObject_Record'Class;
      Path   : Gtk_Tree_Path;
      Column : not null access Gtk_Tree_View_Column_Record'Class)
   is
      pragma Unreferenced (Path, Column);
   begin
      Edit_Selected_Item (Inventory_Window (Obj));
   end On_Row_Activated;

   procedure On_Delete_Clicked (Obj : access GObject_Record'Class) is
      Win    : constant Inventory_Window := Inventory_Window (Obj);
      SKU    : SKU_String;
      Idx    : Item_Count;
      Status : Operation_Status;
   begin
      if not Get_Selected_SKU (Win, SKU) then
         return;
      end if;

      Idx := Find_Index (Win.Store, SKU);
      if Idx = 0 then
         return;
      end if;

      declare
         Item : constant Item_Record := Get_At (Win.Store, Idx);
      begin
         if not Confirm_Dialog
                  (Win,
                   "Delete item ["
                   & To_String (Item.SKU)
                   & "] "
                   & To_String (Item.Name)
                   & "?")
         then
            return;
         end if;
      end;

      Remove_By_SKU (Win.Store, SKU, Status);
      if Status = Ok then
         Refresh_View (Win);
         Auto_Save (Win, "Deleted " & To_String (SKU));
      end if;
   end On_Delete_Clicked;

   procedure Adjust_Selected
     (Win : not null access Inventory_Window_Record'Class; Delta_Qty : Integer)
   is
      SKU    : SKU_String;
      Status : Operation_Status;
   begin
      if not Get_Selected_SKU (Win, SKU) then
         return;
      end if;

      Adjust_Stock (Win.Store, SKU, Delta_Qty, Status);
      if Status = Ok then
         Refresh_View (Win, Keep_SKU => SKU);
         Auto_Save
           (Win,
            "Adjusted "
            & To_String (SKU)
            & " ("
            & (if Delta_Qty > 0 then "+1" else "-1")
            & ")");
      elsif Status = Quantity_Out_Of_Range then
         Set_Status
           (Win,
            "Quantity limit reached for "
            & To_String (SKU)
            & " (0..1,000,000)");
      end if;
   end Adjust_Selected;

   procedure On_Dec_Clicked (Obj : access GObject_Record'Class) is
   begin
      Adjust_Selected (Inventory_Window (Obj), -1);
   end On_Dec_Clicked;

   procedure On_Inc_Clicked (Obj : access GObject_Record'Class) is
   begin
      Adjust_Selected (Inventory_Window (Obj), 1);
   end On_Inc_Clicked;

   procedure Add_CSV_Filter
     (Chooser : Gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog)
   is
      Filter : Gtk.File_Filter.Gtk_File_Filter;
   begin
      Gtk.File_Filter.Gtk_New (Filter);
      Filter.Set_Name ("CSV Files (*.csv)");
      Filter.Add_Pattern ("*.csv");
      Chooser.Add_Filter (Filter);
   end Add_CSV_Filter;

   procedure On_Import_Clicked (Obj : access GObject_Record'Class) is
      Win     : constant Inventory_Window := Inventory_Window (Obj);
      Chooser : Gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;
      Ignored : Gtk_Widget;
      Resp    : Gtk_Response_Type;
   begin
      Gtk.File_Chooser_Dialog.Gtk_New
        (Dialog => Chooser,
         Title  => "Import Inventory CSV",
         Parent => Win,
         Action => Gtk.File_Chooser.Action_Open);
      Ignored := Chooser.Add_Button ("Cancel", Gtk_Response_Cancel);
      Ignored := Chooser.Add_Button ("Import", Gtk_Response_Accept);
      Add_CSV_Filter (Chooser);

      Resp := Chooser.Run;
      if Resp = Gtk_Response_Accept then
         declare
            Chosen_Path : constant String := Chooser.Get_Filename;
            Imported    : Store_Type;
            Load_Res    : Inventory_CSV.Load_Result;
         begin
            Inventory_CSV.Load_From_File (Chosen_Path, Imported, Load_Res);
            if Load_Res.Success then
               Win.Store := Imported;
               Refresh_View (Win);
               Auto_Save
                 (Win,
                  "Imported "
                  & Trim (Natural'Image (Load_Res.Loaded_Count))
                  & " items (skipped "
                  & Trim (Natural'Image (Load_Res.Skipped_Rows))
                  & ")");
            else
               Show_Error_Dialog
                 (Win, "Failed to read CSV file: " & Chosen_Path);
            end if;
         end;
      end if;

      Chooser.Destroy;
   end On_Import_Clicked;

   procedure On_Export_Clicked (Obj : access GObject_Record'Class) is
      Win     : constant Inventory_Window := Inventory_Window (Obj);
      Chooser : Gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;
      Ignored : Gtk_Widget;
      Resp    : Gtk_Response_Type;
   begin
      Gtk.File_Chooser_Dialog.Gtk_New
        (Dialog => Chooser,
         Title  => "Export Inventory CSV",
         Parent => Win,
         Action => Gtk.File_Chooser.Action_Save);
      Ignored := Chooser.Add_Button ("Cancel", Gtk_Response_Cancel);
      Ignored := Chooser.Add_Button ("Export", Gtk_Response_Accept);
      Chooser.Set_Do_Overwrite_Confirmation (True);
      Chooser.Set_Current_Name ("inventory_export.csv");
      Add_CSV_Filter (Chooser);

      Resp := Chooser.Run;
      if Resp = Gtk_Response_Accept then
         declare
            Chosen_Path : constant String := Chooser.Get_Filename;
            Saved       : Boolean;
         begin
            Inventory_CSV.Save_To_File (Win.Store, Chosen_Path, Saved);
            if Saved then
               Set_Status (Win, "Exported CSV to " & Chosen_Path);
            else
               Show_Error_Dialog
                 (Win, "Failed to write CSV file: " & Chosen_Path);
            end if;
         end;
      end if;

      Chooser.Destroy;
   end On_Export_Clicked;

   procedure On_Reset_Clicked (Obj : access GObject_Record'Class) is
      Win : constant Inventory_Window := Inventory_Window (Obj);
   begin
      if not Confirm_Dialog
               (Win,
                "Reset inventory to the 8 built-in sample items? Current changes will be overwritten.")
      then
         return;
      end if;

      Seed_Sample_Data (Win.Store);
      Win.Search_Entry.Set_Text ("");
      Win.Low_Stock_Check.Set_Active (False);
      Refresh_View (Win);
      Auto_Save (Win, "Reset to demo data");
   end On_Reset_Clicked;

   procedure On_Filter_Changed (Obj : access GObject_Record'Class) is
      Win : constant Inventory_Window := Inventory_Window (Obj);
      SKU : SKU_String;
   begin
      if Get_Selected_SKU (Win, SKU) then
         Refresh_View (Win, Keep_SKU => SKU);
      else
         Refresh_View (Win);
      end if;
   end On_Filter_Changed;

   procedure On_Selection_Changed (Obj : access GObject_Record'Class) is
   begin
      Update_Action_Sensitivity (Inventory_Window (Obj));
   end On_Selection_Changed;

   procedure On_Window_Destroy (Obj : access GObject_Record'Class) is
      pragma Unreferenced (Obj);
   begin
      Gtk.Main.Main_Quit;
   end On_Window_Destroy;

   procedure Append_Text_Column
     (View        : Gtk_Tree_View;
      Title       : String;
      Text_Col    : Gint;
      Sort_Col    : Gint;
      Right_Align : Boolean := False;
      Expand      : Boolean := False;
      Min_Width   : Gint := 80)
   is
      Col      : Gtk_Tree_View_Column;
      Renderer : Gtk_Cell_Renderer_Text;
      Ignored  : Gint;
   begin
      Gtk_New (Col);
      Col.Set_Title (Title);
      Col.Set_Resizable (True);
      Col.Set_Sort_Column_Id (Sort_Col);
      Col.Set_Expand (Expand);
      Col.Set_Min_Width (Min_Width);

      Gtk_New (Renderer);
      if Right_Align then
         Renderer.Set_Alignment (1.0, 0.5);
         Col.Set_Alignment (1.0);
      end if;

      Col.Pack_Start (Renderer, Expand => True);
      Col.Add_Attribute (Renderer, "text", Text_Col);
      Ignored := View.Append_Column (Col);
   end Append_Text_Column;

   procedure Append_Status_Column (View : Gtk_Tree_View) is
      Col      : Gtk_Tree_View_Column;
      Renderer : Gtk_Cell_Renderer_Text;
      Ignored  : Gint;
   begin
      Gtk_New (Col);
      Col.Set_Title ("Status");
      Col.Set_Resizable (True);
      Col.Set_Sort_Column_Id (Col_Status_Text);
      Col.Set_Min_Width (95);
      Col.Set_Alignment (0.5);

      Gtk_New (Renderer);
      Renderer.Set_Alignment (0.5, 0.5);
      Col.Pack_Start (Renderer, Expand => True);
      Col.Add_Attribute (Renderer, "text", Col_Status_Text);
      Col.Add_Attribute (Renderer, "foreground", Col_Status_Fg);
      Col.Add_Attribute (Renderer, "weight", Col_Status_Wt);
      Ignored := View.Append_Column (Col);
   end Append_Status_Column;

   procedure Gtk_New (Win : out Inventory_Window; Data_Path : String) is
   begin
      Win := new Inventory_Window_Record;
      Initialize (Win, Data_Path);
   end Gtk_New;

   procedure Initialize
     (Win : not null access Inventory_Window_Record'Class; Data_Path : String)
   is
      Root_Box    : Gtk_Box;
      Toolbar_Box : Gtk_Box;
      Filter_Box  : Gtk_Box;
      Summary_Box : Gtk_Box;
      Scrolled    : Gtk_Scrolled_Window;
      Add_Button  : Gtk_Button;
      Import_Btn  : Gtk_Button;
      Export_Btn  : Gtk_Button;
      Reset_Btn   : Gtk_Button;
      Search_Lbl  : Gtk_Label;
      Sep_1       : Gtk_Separator;
      Sep_2       : Gtk_Separator;
      Load_Res    : Inventory_CSV.Load_Result;
      Saved       : Boolean;
   begin
      Gtk.Window.Initialize (Win, Window_Toplevel);
      Apply_App_CSS;

      Win.Data_Path := To_Unbounded_String (Data_Path);
      Win.Set_Title ("Inventory Manager - Ada / SPARK / GtkAda");
      Win.Set_Default_Size (1080, 640);
      Win.Set_Position (Win_Pos_Center);
      Win.On_Destroy (On_Window_Destroy'Access, Slot => Win);

      --  Load persisted CSV or seed initial demo items
      Inventory_CSV.Load_From_File (Data_Path, Win.Store, Load_Res);
      if not Load_Res.File_Found then
         Seed_Sample_Data (Win.Store);
         Inventory_CSV.Save_To_File (Win.Store, Data_Path, Saved);
      end if;

      Gtk_New_Vbox (Root_Box, Homogeneous => False, Spacing => 0);

      --  Toolbar row
      Gtk_New_Hbox (Toolbar_Box, Homogeneous => False, Spacing => 8);
      Gtk.Style_Context.Get_Style_Context (Toolbar_Box).Add_Class
        ("toolbar-box");

      Gtk_New (Add_Button, "+ Add Item");
      Gtk.Style_Context.Get_Style_Context (Add_Button).Add_Class
        ("suggested-action");
      Add_Button.On_Clicked (On_Add_Clicked'Access, Slot => Win);

      Gtk_New (Win.Edit_Button, "Edit");
      Win.Edit_Button.On_Clicked (On_Edit_Clicked'Access, Slot => Win);

      Gtk_New (Win.Delete_Button, "Delete");
      Win.Delete_Button.On_Clicked (On_Delete_Clicked'Access, Slot => Win);

      Gtk_New_Vseparator (Sep_1);

      Gtk_New (Win.Dec_Button, "Stock -1");
      Win.Dec_Button.On_Clicked (On_Dec_Clicked'Access, Slot => Win);

      Gtk_New (Win.Inc_Button, "Stock +1");
      Win.Inc_Button.On_Clicked (On_Inc_Clicked'Access, Slot => Win);

      Gtk_New_Vseparator (Sep_2);

      Gtk_New (Import_Btn, "Import CSV");
      Import_Btn.On_Clicked (On_Import_Clicked'Access, Slot => Win);

      Gtk_New (Export_Btn, "Export CSV");
      Export_Btn.On_Clicked (On_Export_Clicked'Access, Slot => Win);

      Gtk_New (Reset_Btn, "Reset Demo");
      Reset_Btn.On_Clicked (On_Reset_Clicked'Access, Slot => Win);

      Toolbar_Box.Pack_Start (Add_Button, Expand => False, Fill => False);
      Toolbar_Box.Pack_Start (Win.Edit_Button, Expand => False, Fill => False);
      Toolbar_Box.Pack_Start
        (Win.Delete_Button, Expand => False, Fill => False);
      Toolbar_Box.Pack_Start (Sep_1, Expand => False, Fill => False);
      Toolbar_Box.Pack_Start (Win.Dec_Button, Expand => False, Fill => False);
      Toolbar_Box.Pack_Start (Win.Inc_Button, Expand => False, Fill => False);
      Toolbar_Box.Pack_End (Reset_Btn, Expand => False, Fill => False);
      Toolbar_Box.Pack_End (Export_Btn, Expand => False, Fill => False);
      Toolbar_Box.Pack_End (Import_Btn, Expand => False, Fill => False);
      Toolbar_Box.Pack_End (Sep_2, Expand => False, Fill => False);

      --  Search & filter row
      Gtk_New_Hbox (Filter_Box, Homogeneous => False, Spacing => 10);
      Gtk.Style_Context.Get_Style_Context (Filter_Box).Add_Class
        ("filter-box");

      Gtk_New (Search_Lbl, "Search:");
      Gtk_New (Win.Search_Entry);
      Win.Search_Entry.Set_Placeholder_Text
        ("Filter by SKU, name, or category...");
      Win.Search_Entry.Set_Width_Chars (36);
      Win.Search_Entry.On_Search_Changed
        (On_Filter_Changed'Access, Slot => Win);

      Gtk_New (Win.Low_Stock_Check, "Low Stock Only");
      Win.Low_Stock_Check.On_Toggled (On_Filter_Changed'Access, Slot => Win);

      Gtk_New (Win.Filter_Label, "");

      Filter_Box.Pack_Start (Search_Lbl, Expand => False, Fill => False);
      Filter_Box.Pack_Start (Win.Search_Entry, Expand => True, Fill => True);
      Filter_Box.Pack_Start
        (Win.Low_Stock_Check, Expand => False, Fill => False);
      Filter_Box.Pack_End (Win.Filter_Label, Expand => False, Fill => False);

      --  Table model & TreeView
      Gtk_New
        (Win.List_Model,
         [Guint (Col_SKU)         => GType_String,
          Guint (Col_Name)        => GType_String,
          Guint (Col_Category)    => GType_String,
          Guint (Col_Quantity)    => GType_Int,
          Guint (Col_Min_Stock)   => GType_Int,
          Guint (Col_Price_Text)  => GType_String,
          Guint (Col_Price_Num)   => GType_Double,
          Guint (Col_Total_Text)  => GType_String,
          Guint (Col_Total_Num)   => GType_Double,
          Guint (Col_Status_Text) => GType_String,
          Guint (Col_Status_Fg)   => GType_String,
          Guint (Col_Status_Wt)   => GType_Int]);

      Gtk_New (Win.Tree_View, +Win.List_Model);
      Win.Tree_View.Set_Headers_Visible (True);
      Win.Tree_View.Set_Grid_Lines (Grid_Lines_Horizontal);
      Win.Tree_View.Set_Enable_Search (False);

      Append_Text_Column
        (Win.Tree_View, "SKU", Col_SKU, Col_SKU, False, False, 100);
      Append_Text_Column
        (Win.Tree_View, "Name", Col_Name, Col_Name, False, True, 220);
      Append_Text_Column
        (Win.Tree_View,
         "Category",
         Col_Category,
         Col_Category,
         False,
         False,
         120);
      Append_Text_Column
        (Win.Tree_View, "Qty", Col_Quantity, Col_Quantity, True, False, 80);
      Append_Text_Column
        (Win.Tree_View,
         "Min Stock",
         Col_Min_Stock,
         Col_Min_Stock,
         True,
         False,
         90);
      Append_Text_Column
        (Win.Tree_View,
         "Unit Price",
         Col_Price_Text,
         Col_Price_Num,
         True,
         False,
         110);
      Append_Text_Column
        (Win.Tree_View,
         "Total Value",
         Col_Total_Text,
         Col_Total_Num,
         True,
         False,
         125);
      Append_Status_Column (Win.Tree_View);

      Win.Tree_View.Get_Selection.Set_Mode (Selection_Single);
      Win.Tree_View.Get_Selection.On_Changed
        (On_Selection_Changed'Access, Slot => Win);
      Win.Tree_View.On_Row_Activated (On_Row_Activated'Access, Slot => Win);

      Gtk_New (Scrolled);
      Scrolled.Set_Policy (Policy_Automatic, Policy_Automatic);
      Scrolled.Set_Shadow_Type (Shadow_In);
      Scrolled.Add (Win.Tree_View);

      --  Bottom summary & status bar
      Gtk_New_Hbox (Summary_Box, Homogeneous => False, Spacing => 12);
      Gtk.Style_Context.Get_Style_Context (Summary_Box).Add_Class
        ("summary-bar");

      Gtk_New (Win.Summary_Label, "");
      Win.Summary_Label.Set_Use_Markup (True);

      Gtk_New (Win.Status_Label, "");
      Win.Status_Label.Set_Halign (Align_End);

      Summary_Box.Pack_Start
        (Win.Summary_Label, Expand => False, Fill => False);
      Summary_Box.Pack_End (Win.Status_Label, Expand => True, Fill => True);

      Root_Box.Pack_Start (Toolbar_Box, Expand => False, Fill => False);
      Root_Box.Pack_Start (Filter_Box, Expand => False, Fill => False);
      Root_Box.Pack_Start (Scrolled, Expand => True, Fill => True);
      Root_Box.Pack_Start (Summary_Box, Expand => False, Fill => False);

      Win.Add (Root_Box);
      Refresh_View (Win);

      if Load_Res.File_Found and then Load_Res.Success then
         Set_Status
           (Win,
            "Loaded "
            & Trim (Natural'Image (Load_Res.Loaded_Count))
            & " items from "
            & Data_Path);
      elsif not Load_Res.File_Found then
         Set_Status (Win, "Initialized demo data in " & Data_Path);
      else
         Set_Status (Win, "Warning: failed to load " & Data_Path);
      end if;
   end Initialize;
end Inventory_Window;
