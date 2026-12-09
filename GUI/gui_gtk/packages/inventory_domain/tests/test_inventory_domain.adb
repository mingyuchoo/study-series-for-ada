with Inventory_Store; use Inventory_Store;
with Inventory_Types; use Inventory_Types;

procedure Test_Inventory_Domain is
   procedure Assert (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         raise Program_Error with Message;
      end if;
   end Assert;

   function Build_Item
     (SKU_Text      : String;
      Name_Text     : String;
      Category_Text : String;
      Quantity      : Quantity_Type;
      Min_Stock     : Quantity_Type;
      Unit_Price    : Unit_Price_Type) return Item_Record
   is
      SKU      : SKU_String;
      Name     : Name_String;
      Category : Category_String;
      Valid_S  : Boolean;
      Valid_N  : Boolean;
      Valid_C  : Boolean;
   begin
      Make_SKU (SKU_Text, SKU, Valid_S);
      Make_Name (Name_Text, Name, Valid_N);
      Make_Category (Category_Text, Category, Valid_C);
      Assert (Valid_S and Valid_N and Valid_C, "Failed to build valid item");
      return
        (SKU        => SKU,
         Name       => Name,
         Category   => Category,
         Quantity   => Quantity,
         Min_Stock  => Min_Stock,
         Unit_Price => Unit_Price);
   end Build_Item;

   Store   : Store_Type;
   Status  : Operation_Status;
   SKU     : SKU_String;
   Valid   : Boolean;
   Summary : Summary_Record;
   Item_A  : constant Item_Record :=
     Build_Item
       ("sku-001", "Mechanical Keyboard", "Peripherals", 12, 5, 89_000);
   Item_B  : constant Item_Record :=
     Build_Item ("SKU-002", "USB-C Hub", "Accessories", 3, 10, 45_000);
   Item_C  : constant Item_Record :=
     Build_Item ("SKU-003", "NVMe SSD 1TB", "Storage", 20, 5, 130_000);
begin
   --  SKU normalization and validation
   Make_SKU ("  ab-12  ", SKU, Valid);
   Assert (Valid and then To_String (SKU) = "AB-12", "SKU trim/upper failed");

   Make_SKU ("   ", SKU, Valid);
   Assert (not Valid, "Empty SKU must be rejected");

   Make_SKU ("BAD SKU", SKU, Valid);
   Assert (not Valid, "SKU with internal space must be rejected");

   --  Initialize and Create
   Initialize (Store);
   Assert (Count (Store) = 0, "Initialized store must be empty");

   Add_Item (Store, Item_A, Status);
   Assert (Status = Ok and then Count (Store) = 1, "Add Item_A failed");

   Add_Item (Store, Item_A, Status);
   Assert
     (Status = Duplicate_SKU and then Count (Store) = 1,
      "Duplicate SKU must be rejected");

   Add_Item (Store, Item_B, Status);
   Assert (Status = Ok and then Count (Store) = 2, "Add Item_B failed");

   Add_Item (Store, Item_C, Status);
   Assert (Status = Ok and then Count (Store) = 3, "Add Item_C failed");

   --  Summary check
   Summary := Compute_Summary (Store);
   Assert (Summary.Item_Total = 3, "Summary item total mismatch");
   Assert (Summary.Total_Quantity = 35, "Summary quantity mismatch");
   Assert
     (Summary.Total_Value = 12 * 89_000 + 3 * 45_000 + 20 * 130_000,
      "Summary value mismatch");
   Assert (Summary.Low_Stock_Count = 1, "Summary low stock count mismatch");

   --  Update existing item (including SKU rename and duplicate conflict check)
   Update_Item (Store, Item_B.SKU, Item_A, Status);
   Assert
     (Status = Duplicate_SKU,
      "Renaming to another existing SKU must be rejected");

   declare
      Updated_B : Item_Record := Item_B;
   begin
      Make_SKU ("SKU-002X", Updated_B.SKU, Valid);
      Assert (Valid, "Updated SKU invalid");
      Updated_B.Quantity := 15;
      Update_Item (Store, Item_B.SKU, Updated_B, Status);
      Assert (Status = Ok, "Update Item_B failed");
      Assert
        (not Contains_SKU (Store, Item_B.SKU)
         and then Contains_SKU (Store, Updated_B.SKU),
         "Updated SKU lookup failed");
   end;

   --  Adjust quantity bounds
   Adjust_Quantity (Store, Item_A.SKU, -5, Status);
   Assert
     (Status = Ok
      and then Get_At (Store, Find_Index (Store, Item_A.SKU)).Quantity = 7,
      "Decrement quantity failed");

   Adjust_Quantity (Store, Item_A.SKU, -100, Status);
   Assert
     (Status = Quantity_Out_Of_Range,
      "Negative resulting quantity must be rejected");

   --  Delete preserves order of remaining items
   Delete_Item (Store, Item_A.SKU, Status);
   Assert
     (Status = Ok
      and then Count (Store) = 2
      and then not Contains_SKU (Store, Item_A.SKU),
      "Delete Item_A failed");
   Assert
     (To_String (Get_At (Store, 1).SKU) = "SKU-002X"
      and then To_String (Get_At (Store, 2).SKU) = "SKU-003",
      "Delete did not preserve remaining item order");

   Delete_Item (Store, Item_A.SKU, Status);
   Assert (Status = Not_Found, "Deleting absent SKU must return Not_Found");
end Test_Inventory_Domain;
