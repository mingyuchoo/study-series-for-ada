with Gtk.Window;      use Gtk.Window;
with Inventory_Store; use Inventory_Store;
with Inventory_Types; use Inventory_Types;

package Inventory_Dialog is
   type Dialog_Mode is (Add_Mode, Edit_Mode);

   procedure Run_Item_Dialog
     (Parent       : Gtk_Window;
      Mode         : Dialog_Mode;
      Store        : Store_Type;
      Original_SKU : SKU_String;
      Initial_Item : Item_Record;
      Result_Item  : out Item_Record;
      Accepted     : out Boolean);
end Inventory_Dialog;
