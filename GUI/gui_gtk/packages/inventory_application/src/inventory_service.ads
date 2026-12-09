with Inventory_Store; use Inventory_Store;
with Inventory_Types; use Inventory_Types;

package Inventory_Service
  with SPARK_Mode => On
is
   type Filter_Mode is (All_Items, Low_Stock_Only);

   type Index_List is array (Item_Index) of Item_Index;

   procedure Seed_Sample_Data (Store : out Store_Type)
   with Post => Valid_Store (Store) and then Count (Store) > 0;

   procedure Create_From_Fields
     (Store         : in out Store_Type;
      SKU_Text      : String;
      Name_Text     : String;
      Category_Text : String;
      Quantity      : Quantity_Type;
      Min_Stock     : Quantity_Type;
      Unit_Price    : Unit_Price_Type;
      Status        : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post => Valid_Store (Store) and then Count (Store) >= Count (Store'Old);

   procedure Update_From_Fields
     (Store         : in out Store_Type;
      Original_SKU  : SKU_String;
      SKU_Text      : String;
      Name_Text     : String;
      Category_Text : String;
      Quantity      : Quantity_Type;
      Min_Stock     : Quantity_Type;
      Unit_Price    : Unit_Price_Type;
      Status        : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post => Valid_Store (Store) and then Count (Store) = Count (Store'Old);

   procedure Remove_By_SKU
     (Store  : in out Store_Type;
      SKU    : SKU_String;
      Status : out Operation_Status)
   with Pre => Valid_Store (Store), Post => Valid_Store (Store);

   procedure Adjust_Stock
     (Store     : in out Store_Type;
      SKU       : SKU_String;
      Delta_Qty : Integer;
      Status    : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post => Valid_Store (Store) and then Count (Store) = Count (Store'Old);

   function Matches_Filter
     (Item : Item_Record; Query : String; Mode : Filter_Mode) return Boolean
   with Pre => Is_Valid_Item (Item);

   procedure Get_Filtered_Indices
     (Store        : Store_Type;
      Query        : String;
      Mode         : Filter_Mode;
      Indices      : out Index_List;
      Result_Count : out Item_Count)
   with
     Pre  => Valid_Store (Store),
     Post =>
       Result_Count <= Count (Store)
       and then (for all I in 1 .. Result_Count =>
                   Indices (I) <= Count (Store));
end Inventory_Service;
