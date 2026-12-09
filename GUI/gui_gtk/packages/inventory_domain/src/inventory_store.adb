package body Inventory_Store
  with SPARK_Mode => On
is
   function Find_Index (Store : Store_Type; SKU : SKU_String) return Item_Count
   is
   begin
      for I in 1 .. Store.Length loop
         pragma
           Loop_Invariant
             (for all K in 1 .. I - 1 =>
                not SKU_Equal (Store.Items (K).SKU, SKU));
         if SKU_Equal (Store.Items (I).SKU, SKU) then
            return I;
         end if;
      end loop;

      return 0;
   end Find_Index;

   procedure Initialize (Store : out Store_Type) is
   begin
      Store := (Length => 0, Items => [others => Empty_Item]);
   end Initialize;

   procedure Add_Item
     (Store  : in out Store_Type;
      Item   : Item_Record;
      Status : out Operation_Status) is
   begin
      if not Is_Valid_Item (Item) then
         Status := Invalid_Item;
         return;
      end if;

      if Find_Index (Store, Item.SKU) > 0 then
         Status := Duplicate_SKU;
         return;
      end if;

      if Store.Length = Max_Items then
         Status := Store_Full;
         return;
      end if;

      Store.Length := Store.Length + 1;
      Store.Items (Store.Length) := Item;
      Status := Ok;
   end Add_Item;

   procedure Update_Item
     (Store        : in out Store_Type;
      Original_SKU : SKU_String;
      Updated      : Item_Record;
      Status       : out Operation_Status)
   is
      Target_Idx   : constant Item_Count := Find_Index (Store, Original_SKU);
      Conflict_Idx : Item_Count;
   begin
      if not Is_Valid_Item (Updated) then
         Status := Invalid_Item;
         return;
      end if;

      if Target_Idx = 0 then
         Status := Not_Found;
         return;
      end if;

      Conflict_Idx := Find_Index (Store, Updated.SKU);
      if Conflict_Idx > 0 and then Conflict_Idx /= Target_Idx then
         Status := Duplicate_SKU;
         return;
      end if;

      Store.Items (Target_Idx) := Updated;
      Status := Ok;
   end Update_Item;

   procedure Delete_Item
     (Store  : in out Store_Type;
      SKU    : SKU_String;
      Status : out Operation_Status)
   is
      Target_Idx : constant Item_Count := Find_Index (Store, SKU);
      Old_Length : constant Item_Count := Store.Length;
   begin
      if Target_Idx = 0 then
         Status := Not_Found;
         return;
      end if;

      for I in Target_Idx .. Old_Length - 1 loop
         pragma Loop_Invariant (Store.Length = Old_Length);
         pragma
           Loop_Invariant
             (for all K in 1 .. Target_Idx - 1 =>
                Store.Items (K) = Store'Loop_Entry.Items (K));
         pragma
           Loop_Invariant
             (for all K in Target_Idx .. I - 1 =>
                Store.Items (K) = Store'Loop_Entry.Items (K + 1));
         pragma
           Loop_Invariant
             (for all K in I .. Old_Length =>
                Store.Items (K) = Store'Loop_Entry.Items (K));
         Store.Items (I) := Store.Items (I + 1);
      end loop;

      Store.Items (Old_Length) := Empty_Item;
      Store.Length := Old_Length - 1;
      Status := Ok;
   end Delete_Item;

   procedure Adjust_Quantity
     (Store     : in out Store_Type;
      SKU       : SKU_String;
      Delta_Qty : Integer;
      Status    : out Operation_Status)
   is
      Target_Idx : constant Item_Count := Find_Index (Store, SKU);
      Current    : Long_Long_Integer;
      Next_Value : Long_Long_Integer;
   begin
      if Target_Idx = 0 then
         Status := Not_Found;
         return;
      end if;

      Current := Long_Long_Integer (Store.Items (Target_Idx).Quantity);
      Next_Value := Current + Long_Long_Integer (Delta_Qty);

      if Next_Value < 0 or else Next_Value > Long_Long_Integer (Max_Quantity)
      then
         Status := Quantity_Out_Of_Range;
         return;
      end if;

      Store.Items (Target_Idx).Quantity := Quantity_Type (Next_Value);
      Status := Ok;
   end Adjust_Quantity;

   function Compute_Summary (Store : Store_Type) return Summary_Record is
      Total_Qty : Total_Quantity_Type := 0;
      Total_Val : Total_Value_Type := 0;
      Low_Count : Item_Count := 0;
      Item      : Item_Record;
   begin
      for I in 1 .. Store.Length loop
         pragma
           Loop_Invariant
             (Total_Qty
                <= Long_Long_Integer (I - 1)
                   * Long_Long_Integer (Max_Quantity));
         pragma
           Loop_Invariant
             (Total_Val <= Long_Long_Integer (I - 1) * Max_Line_Value);
         pragma Loop_Invariant (Low_Count <= I - 1);

         Item := Store.Items (I);
         Total_Qty := Total_Qty + Long_Long_Integer (Item.Quantity);
         Total_Val := Total_Val + Line_Value (Item);

         if Is_Low_Stock (Item) then
            Low_Count := Low_Count + 1;
         end if;
      end loop;

      return
        (Item_Total      => Store.Length,
         Total_Quantity  => Total_Qty,
         Total_Value     => Total_Val,
         Low_Stock_Count => Low_Count);
   end Compute_Summary;
end Inventory_Store;
