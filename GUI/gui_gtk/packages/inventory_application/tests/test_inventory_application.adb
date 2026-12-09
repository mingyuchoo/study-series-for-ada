with Inventory_Service; use Inventory_Service;
with Inventory_Store;   use Inventory_Store;
with Inventory_Types;   use Inventory_Types;

procedure Test_Inventory_Application is
   procedure Assert (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         raise Program_Error with Message;
      end if;
   end Assert;

   Store        : Store_Type;
   Status       : Operation_Status;
   Indices      : Index_List;
   Result_Count : Item_Count;
   Orig_SKU     : SKU_String;
   Valid        : Boolean;
begin
   Seed_Sample_Data (Store);
   Assert (Count (Store) = 8, "Expected 8 seeded items");

   --  Create new item from raw fields
   Create_From_Fields
     (Store         => Store,
      SKU_Text      => "  cam-009  ",
      Name_Text     => "4K Webcam Pro",
      Category_Text => "Peripherals",
      Quantity      => 3,
      Min_Stock     => 5,
      Unit_Price    => 145_000,
      Status        => Status);
   Assert
     (Status = Ok and then Count (Store) = 9, "Create_From_Fields failed");

   --  Filter by text query (case-insensitive)
   Get_Filtered_Indices (Store, "webcam", All_Items, Indices, Result_Count);
   Assert (Result_Count = 1, "Text search should find 1 webcam item");
   Assert
     (To_String (Get_At (Store, Indices (1)).SKU) = "CAM-009",
      "Matched item SKU mismatch");

   --  Filter low stock only
   Get_Filtered_Indices (Store, "", Low_Stock_Only, Indices, Result_Count);
   Assert (Result_Count = 4, "Expected 4 low stock items (3 seeded + webcam)");

   --  Filter low stock + query
   Get_Filtered_Indices
     (Store, "peripherals", Low_Stock_Only, Indices, Result_Count);
   Assert
     (Result_Count = 2,
      "Expected 2 low-stock items in Peripherals (mouse + webcam)");

   --  Update item so it is no longer low stock
   Make_SKU ("CAM-009", Orig_SKU, Valid);
   Assert (Valid, "SKU parse failed");

   Update_From_Fields
     (Store         => Store,
      Original_SKU  => Orig_SKU,
      SKU_Text      => "CAM-009",
      Name_Text     => "4K Webcam Pro",
      Category_Text => "Peripherals",
      Quantity      => 12,
      Min_Stock     => 5,
      Unit_Price    => 145_000,
      Status        => Status);
   Assert (Status = Ok, "Update_From_Fields failed");

   Get_Filtered_Indices (Store, "", Low_Stock_Only, Indices, Result_Count);
   Assert (Result_Count = 3, "Low stock count should drop to 3 after restock");

   --  Adjust stock and remove
   Adjust_Stock (Store, Orig_SKU, -2, Status);
   Assert (Status = Ok, "Adjust_Stock failed");

   Remove_By_SKU (Store, Orig_SKU, Status);
   Assert (Status = Ok and then Count (Store) = 8, "Remove_By_SKU failed");
end Test_Inventory_Application;
