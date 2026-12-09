with Glib;               use Glib;
with Gtk.Box;            use Gtk.Box;
with Gtk.Combo_Box_Text; use Gtk.Combo_Box_Text;
with Gtk.Dialog;         use Gtk.Dialog;
with Gtk.GEntry;         use Gtk.GEntry;
with Gtk.Grid;           use Gtk.Grid;
with Gtk.Label;          use Gtk.Label;
with Gtk.Spin_Button;    use Gtk.Spin_Button;
with Gtk.Widget;         use Gtk.Widget;

package body Inventory_Dialog is
   procedure Populate_Categories
     (Combo : Gtk_Combo_Box_Text; Store : Store_Type; Initial_Text : String)
   is
      type Category_List is
        array (Positive range <>) of access constant String;
      Cat_1    : aliased constant String := "Peripherals";
      Cat_2    : aliased constant String := "Displays";
      Cat_3    : aliased constant String := "Storage";
      Cat_4    : aliased constant String := "Accessories";
      Cat_5    : aliased constant String := "Networking";
      Cat_6    : aliased constant String := "Audio";
      Defaults : constant Category_List :=
        [Cat_1'Access,
         Cat_2'Access,
         Cat_3'Access,
         Cat_4'Access,
         Cat_5'Access,
         Cat_6'Access];

      Seen       : array (1 .. Max_Items + 16) of Category_String;
      Seen_Count : Natural := 0;

      procedure Add_Unique (Text : String) is
         Cat   : Category_String;
         Valid : Boolean;
      begin
         Make_Category (Text, Cat, Valid);
         if not Valid then
            return;
         end if;

         for I in 1 .. Seen_Count loop
            if Seen (I) = Cat then
               return;
            end if;
         end loop;

         if Seen_Count < Seen'Last then
            Seen_Count := Seen_Count + 1;
            Seen (Seen_Count) := Cat;
            Combo.Append_Text (To_String (Cat));
         end if;
      end Add_Unique;
   begin
      for Item_Ptr of Defaults loop
         Add_Unique (Item_Ptr.all);
      end loop;

      for I in 1 .. Count (Store) loop
         Add_Unique (To_String (Get_At (Store, I).Category));
      end loop;

      if Initial_Text'Length > 0 then
         Add_Unique (Initial_Text);
      end if;
   end Populate_Categories;

   function Make_Field_Label (Text : String) return Gtk_Label is
      Lbl : Gtk_Label;
   begin
      Gtk_New (Lbl, Text);
      Lbl.Set_Halign (Align_End);
      return Lbl;
   end Make_Field_Label;

   procedure Run_Item_Dialog
     (Parent       : Gtk_Window;
      Mode         : Dialog_Mode;
      Store        : Store_Type;
      Original_SKU : SKU_String;
      Initial_Item : Item_Record;
      Result_Item  : out Item_Record;
      Accepted     : out Boolean)
   is
      Title : constant String :=
        (if Mode = Add_Mode
         then "Add Inventory Item"
         else "Edit Inventory Item");

      Dialog         : Gtk_Dialog;
      Content_Box    : Gtk_Box;
      Grid           : Gtk_Grid;
      SKU_Entry      : Gtk_Entry;
      Name_Entry     : Gtk_Entry;
      Category_Combo : Gtk_Combo_Box_Text;
      Category_Entry : Gtk_Entry;
      Qty_Spin       : Gtk_Spin_Button;
      Min_Spin       : Gtk_Spin_Button;
      Price_Spin     : Gtk_Spin_Button;
      Error_Label    : Gtk_Label;
      Ignored_Button : Gtk_Widget;
      Response       : Gtk_Response_Type;
   begin
      Result_Item := Empty_Item;
      Accepted := False;

      Gtk_New
        (Dialog => Dialog,
         Title  => Title,
         Parent => Parent,
         Flags  => Modal or Destroy_With_Parent);
      Dialog.Set_Default_Size (440, 320);

      Ignored_Button := Dialog.Add_Button ("Cancel", Gtk_Response_Cancel);
      Ignored_Button := Dialog.Add_Button ("Save", Gtk_Response_Accept);
      Dialog.Set_Default_Response (Gtk_Response_Accept);

      Content_Box := Dialog.Get_Content_Area;

      Gtk_New (Grid);
      Grid.Set_Border_Width (16);
      Grid.Set_Row_Spacing (10);
      Grid.Set_Column_Spacing (12);

      Gtk_New (SKU_Entry);
      SKU_Entry.Set_Max_Length (Gint (Max_SKU_Length));
      SKU_Entry.Set_Placeholder_Text ("e.g. KB-0009 (no spaces)");
      SKU_Entry.Set_Hexpand (True);
      SKU_Entry.Set_Activates_Default (True);

      Gtk_New (Name_Entry);
      Name_Entry.Set_Max_Length (Gint (Max_Name_Length));
      Name_Entry.Set_Placeholder_Text ("Product name");
      Name_Entry.Set_Hexpand (True);
      Name_Entry.Set_Activates_Default (True);

      Gtk_New_With_Entry (Category_Combo);
      Category_Combo.Set_Hexpand (True);
      Category_Entry := Gtk_Entry (Category_Combo.Get_Child);
      Category_Entry.Set_Max_Length (Gint (Max_Category_Length));
      Category_Entry.Set_Placeholder_Text ("Select or type category");
      Category_Entry.Set_Activates_Default (True);

      Gtk_New
        (Spin_Button => Qty_Spin,
         Min         => 0.0,
         Max         => Gdouble (Max_Quantity),
         Step        => 1.0);
      Qty_Spin.Set_Digits (0);
      Qty_Spin.Set_Numeric (True);
      Qty_Spin.Set_Hexpand (True);

      Gtk_New
        (Spin_Button => Min_Spin,
         Min         => 0.0,
         Max         => Gdouble (Max_Quantity),
         Step        => 1.0);
      Min_Spin.Set_Digits (0);
      Min_Spin.Set_Numeric (True);
      Min_Spin.Set_Hexpand (True);

      Gtk_New
        (Spin_Button => Price_Spin,
         Min         => 0.0,
         Max         => Gdouble (Max_Unit_Price),
         Step        => 1_000.0);
      Price_Spin.Set_Digits (0);
      Price_Spin.Set_Numeric (True);
      Price_Spin.Set_Hexpand (True);

      if Mode = Edit_Mode then
         SKU_Entry.Set_Text (To_String (Initial_Item.SKU));
         Name_Entry.Set_Text (To_String (Initial_Item.Name));
         Populate_Categories
           (Category_Combo, Store, To_String (Initial_Item.Category));
         Category_Entry.Set_Text (To_String (Initial_Item.Category));
         Qty_Spin.Set_Value (Gdouble (Initial_Item.Quantity));
         Min_Spin.Set_Value (Gdouble (Initial_Item.Min_Stock));
         Price_Spin.Set_Value (Gdouble (Initial_Item.Unit_Price));
      else
         Populate_Categories (Category_Combo, Store, "");
         Category_Entry.Set_Text ("Peripherals");
         Qty_Spin.Set_Value (10.0);
         Min_Spin.Set_Value (5.0);
         Price_Spin.Set_Value (10_000.0);
      end if;

      Gtk_New (Error_Label, "");
      Error_Label.Set_Halign (Align_Start);
      Error_Label.Set_Line_Wrap (True);
      Error_Label.Set_Use_Markup (True);

      Grid.Attach (Make_Field_Label ("SKU *"), 0, 0, 1, 1);
      Grid.Attach (SKU_Entry, 1, 0, 1, 1);

      Grid.Attach (Make_Field_Label ("Name *"), 0, 1, 1, 1);
      Grid.Attach (Name_Entry, 1, 1, 1, 1);

      Grid.Attach (Make_Field_Label ("Category *"), 0, 2, 1, 1);
      Grid.Attach (Category_Combo, 1, 2, 1, 1);

      Grid.Attach (Make_Field_Label ("Quantity"), 0, 3, 1, 1);
      Grid.Attach (Qty_Spin, 1, 3, 1, 1);

      Grid.Attach (Make_Field_Label ("Min Stock"), 0, 4, 1, 1);
      Grid.Attach (Min_Spin, 1, 4, 1, 1);

      Grid.Attach (Make_Field_Label ("Unit Price"), 0, 5, 1, 1);
      Grid.Attach (Price_Spin, 1, 5, 1, 1);

      Grid.Attach (Error_Label, 0, 6, 2, 1);

      Content_Box.Pack_Start
        (Grid, Expand => True, Fill => True, Padding => 0);
      Dialog.Show_All;

      loop
         Response := Dialog.Run;
         exit when Response /= Gtk_Response_Accept;

         Qty_Spin.Update;
         Min_Spin.Update;
         Price_Spin.Update;

         declare
            SKU      : SKU_String;
            Name     : Name_String;
            Category : Category_String;
            Valid_S  : Boolean;
            Valid_N  : Boolean;
            Valid_C  : Boolean;
            Conflict : Item_Count;
            Orig_Idx : Item_Count;
         begin
            Make_SKU (SKU_Entry.Get_Text, SKU, Valid_S);
            Make_Name (Name_Entry.Get_Text, Name, Valid_N);
            Make_Category (Category_Entry.Get_Text, Category, Valid_C);

            if not Valid_S then
               Error_Label.Set_Markup
                 ("<span foreground='#c62828'>SKU is required (1..24 printable ASCII chars, no spaces).</span>");
               SKU_Entry.Grab_Focus;
            elsif not Valid_N then
               Error_Label.Set_Markup
                 ("<span foreground='#c62828'>Name is required (1..80 characters).</span>");
               Name_Entry.Grab_Focus;
            elsif not Valid_C then
               Error_Label.Set_Markup
                 ("<span foreground='#c62828'>Category is required (1..40 characters).</span>");
               Category_Entry.Grab_Focus;
            else
               Conflict := Find_Index (Store, SKU);
               Orig_Idx :=
                 (if Mode = Edit_Mode
                  then Find_Index (Store, Original_SKU)
                  else 0);

               if Conflict > 0 and then Conflict /= Orig_Idx then
                  Error_Label.Set_Markup
                    ("<span foreground='#c62828'>SKU already exists in inventory. Choose a unique SKU.</span>");
                  SKU_Entry.Grab_Focus;
               elsif Mode = Add_Mode and then Count (Store) = Max_Items then
                  Error_Label.Set_Markup
                    ("<span foreground='#c62828'>Inventory capacity limit reached (256 items).</span>");
               else
                  Result_Item :=
                    (SKU        => SKU,
                     Name       => Name,
                     Category   => Category,
                     Quantity   => Quantity_Type (Qty_Spin.Get_Value_As_Int),
                     Min_Stock  => Quantity_Type (Min_Spin.Get_Value_As_Int),
                     Unit_Price =>
                       Unit_Price_Type (Price_Spin.Get_Value_As_Int));
                  Accepted := True;
                  exit;
               end if;
            end if;
         end;
      end loop;

      Dialog.Destroy;
   end Run_Item_Dialog;
end Inventory_Dialog;
