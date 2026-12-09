with Inventory_Types; use Inventory_Types;

package Inventory_Store
  with SPARK_Mode => On
is
   subtype Item_Count is Natural range 0 .. Max_Items;
   subtype Item_Index is Positive range 1 .. Max_Items;

   type Store_Type is private;

   type Summary_Record is record
      Item_Total      : Item_Count := 0;
      Total_Quantity  : Total_Quantity_Type := 0;
      Total_Value     : Total_Value_Type := 0;
      Low_Stock_Count : Item_Count := 0;
   end record;

   function Count (Store : Store_Type) return Item_Count;

   function Get_At (Store : Store_Type; Index : Item_Index) return Item_Record
   with Pre => Index <= Count (Store);

   function Valid_Store (Store : Store_Type) return Boolean
   is ((for all I in 1 .. Count (Store) => Is_Valid_Item (Get_At (Store, I)))
       and then (for all I in 1 .. Count (Store) =>
                   (for all J in 1 .. Count (Store) =>
                      (if I /= J
                       then
                         not SKU_Equal
                               (Get_At (Store, I).SKU,
                                Get_At (Store, J).SKU)))));

   function Find_Index (Store : Store_Type; SKU : SKU_String) return Item_Count
   with
     Post =>
       Find_Index'Result <= Count (Store)
       and then (if Find_Index'Result = 0
                 then
                   (for all I in 1 .. Count (Store) =>
                      not SKU_Equal (Get_At (Store, I).SKU, SKU))
                 else
                   Find_Index'Result in 1 .. Count (Store)
                   and then SKU_Equal
                              (Get_At (Store, Find_Index'Result).SKU, SKU));

   function Contains_SKU (Store : Store_Type; SKU : SKU_String) return Boolean
   is (Find_Index (Store, SKU) > 0);

   procedure Initialize (Store : out Store_Type)
   with Post => Count (Store) = 0 and then Valid_Store (Store);

   procedure Add_Item
     (Store  : in out Store_Type;
      Item   : Item_Record;
      Status : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post =>
       Valid_Store (Store)
       and then (Status = Ok)
                = (Is_Valid_Item (Item)
                   and then not Contains_SKU (Store'Old, Item.SKU)
                   and then Count (Store'Old) < Max_Items)
       and then (if Status = Ok
                 then
                   Count (Store) = Count (Store'Old) + 1
                   and then Contains_SKU (Store, Item.SKU)
                 else Count (Store) = Count (Store'Old));

   procedure Update_Item
     (Store        : in out Store_Type;
      Original_SKU : SKU_String;
      Updated      : Item_Record;
      Status       : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post =>
       Valid_Store (Store)
       and then Count (Store) = Count (Store'Old)
       and then (if Status = Ok then Contains_SKU (Store, Updated.SKU));

   procedure Delete_Item
     (Store  : in out Store_Type;
      SKU    : SKU_String;
      Status : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post =>
       Valid_Store (Store)
       and then (if Status = Ok
                 then
                   Count (Store) = Count (Store'Old) - 1
                   and then not Contains_SKU (Store, SKU)
                 else Count (Store) = Count (Store'Old));

   procedure Adjust_Quantity
     (Store     : in out Store_Type;
      SKU       : SKU_String;
      Delta_Qty : Integer;
      Status    : out Operation_Status)
   with
     Pre  => Valid_Store (Store),
     Post => Valid_Store (Store) and then Count (Store) = Count (Store'Old);

   function Compute_Summary (Store : Store_Type) return Summary_Record
   with
     Pre  => Valid_Store (Store),
     Post =>
       Compute_Summary'Result.Item_Total = Count (Store)
       and then Compute_Summary'Result.Low_Stock_Count <= Count (Store);

private
   type Item_Array is array (Item_Index) of Item_Record;

   type Store_Type is record
      Length : Item_Count := 0;
      Items  : Item_Array := [others => Empty_Item];
   end record;

   function Count (Store : Store_Type) return Item_Count
   is (Store.Length);

   function Get_At (Store : Store_Type; Index : Item_Index) return Item_Record
   is (Store.Items (Index));
end Inventory_Store;
