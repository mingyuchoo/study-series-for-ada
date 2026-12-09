with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Gtk.Button;            use Gtk.Button;
with Gtk.Check_Button;      use Gtk.Check_Button;
with Gtk.Label;             use Gtk.Label;
with Gtk.List_Store;        use Gtk.List_Store;
with Gtk.Search_Entry;      use Gtk.Search_Entry;
with Gtk.Tree_View;         use Gtk.Tree_View;
with Gtk.Window;            use Gtk.Window;
with Inventory_Store;       use Inventory_Store;

package Inventory_Window is
   type Inventory_Window_Record is new Gtk_Window_Record with record
      Store           : Store_Type;
      Data_Path       : Unbounded_String;
      List_Model      : Gtk_List_Store;
      Tree_View       : Gtk_Tree_View;
      Search_Entry    : Gtk_Search_Entry;
      Low_Stock_Check : Gtk_Check_Button;
      Filter_Label    : Gtk_Label;
      Summary_Label   : Gtk_Label;
      Status_Label    : Gtk_Label;
      Edit_Button     : Gtk_Button;
      Delete_Button   : Gtk_Button;
      Dec_Button      : Gtk_Button;
      Inc_Button      : Gtk_Button;
   end record;

   type Inventory_Window is access all Inventory_Window_Record'Class;

   procedure Gtk_New (Win : out Inventory_Window; Data_Path : String);

   procedure Initialize
     (Win : not null access Inventory_Window_Record'Class; Data_Path : String);
end Inventory_Window;
