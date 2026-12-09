package body Inventory_Service
  with SPARK_Mode => On
is
   function Contains_Ignore_Case
     (Haystack : String; Needle : String) return Boolean
   is
      H_Pos      : Positive;
      N_Pos      : Positive;
      Matched    : Boolean;
      Last_Start : Positive;
   begin
      if Needle'Length = 0 then
         return True;
      end if;

      if Haystack'Length < Needle'Length then
         return False;
      end if;

      Last_Start := Haystack'First + (Haystack'Length - Needle'Length);

      for Start_Pos in Haystack'First .. Last_Start loop
         H_Pos := Start_Pos;
         N_Pos := Needle'First;
         Matched := True;

         for Step in 1 .. Needle'Length loop
            pragma Loop_Invariant (H_Pos = Start_Pos + (Step - 1));
            pragma Loop_Invariant (N_Pos = Needle'First + (Step - 1));

            if To_Upper_ASCII (Haystack (H_Pos))
              /= To_Upper_ASCII (Needle (N_Pos))
            then
               Matched := False;
               exit;
            end if;

            if Step < Needle'Length then
               H_Pos := H_Pos + 1;
               N_Pos := N_Pos + 1;
            end if;
         end loop;

         if Matched then
            return True;
         end if;
      end loop;

      return False;
   end Contains_Ignore_Case;

   procedure Trim_Query
     (Raw       : String;
      First_Pos : out Positive;
      Last_Pos  : out Natural;
      Has_Chars : out Boolean)
   with
     Always_Terminates,
     Post =>
       (if Has_Chars
        then
          Raw'Length > 0
          and then First_Pos in Raw'Range
          and then Last_Pos in Raw'Range
          and then First_Pos <= Last_Pos
        else First_Pos = 1 and then Last_Pos = 0)
   is
      Start_Idx : Positive;
      End_Idx   : Positive;
   begin
      First_Pos := 1;
      Last_Pos := 0;
      Has_Chars := False;

      if Raw'Length = 0 then
         return;
      end if;

      Start_Idx := Raw'First;
      loop
         pragma Loop_Invariant (Start_Idx in Raw'Range);
         pragma Loop_Variant (Increases => Start_Idx);
         exit when Raw (Start_Idx) /= ' ';
         if Start_Idx = Raw'Last then
            return;
         end if;
         Start_Idx := Start_Idx + 1;
      end loop;

      End_Idx := Raw'Last;
      loop
         pragma Loop_Invariant (End_Idx in Start_Idx .. Raw'Last);
         pragma Loop_Variant (Decreases => End_Idx);
         exit when Raw (End_Idx) /= ' ';
         exit when End_Idx = Start_Idx;
         End_Idx := End_Idx - 1;
      end loop;

      First_Pos := Start_Idx;
      Last_Pos := End_Idx;
      Has_Chars := True;
   end Trim_Query;

   procedure Build_From_Fields
     (SKU_Text      : String;
      Name_Text     : String;
      Category_Text : String;
      Quantity      : Quantity_Type;
      Min_Stock     : Quantity_Type;
      Unit_Price    : Unit_Price_Type;
      Item          : out Item_Record;
      Valid         : out Boolean)
   with Post => (if Valid then Is_Valid_Item (Item))
   is
      SKU      : SKU_String;
      Name     : Name_String;
      Category : Category_String;
      Valid_S  : Boolean;
      Valid_N  : Boolean;
      Valid_C  : Boolean;
   begin
      Item := Empty_Item;
      Valid := False;

      Make_SKU (SKU_Text, SKU, Valid_S);
      Make_Name (Name_Text, Name, Valid_N);
      Make_Category (Category_Text, Category, Valid_C);

      if Valid_S and then Valid_N and then Valid_C then
         Item :=
           (SKU        => SKU,
            Name       => Name,
            Category   => Category,
            Quantity   => Quantity,
            Min_Stock  => Min_Stock,
            Unit_Price => Unit_Price);
         Valid := True;
      end if;
   end Build_From_Fields;

   procedure Seed_One
     (Store         : in out Store_Type;
      SKU_Text      : String;
      Name_Text     : String;
      Category_Text : String;
      Quantity      : Quantity_Type;
      Min_Stock     : Quantity_Type;
      Unit_Price    : Unit_Price_Type)
   with
     Pre  => Valid_Store (Store),
     Post => Valid_Store (Store) and then Count (Store) >= Count (Store'Old)
   is
      Ignored : Operation_Status;
   begin
      Create_From_Fields
        (Store         => Store,
         SKU_Text      => SKU_Text,
         Name_Text     => Name_Text,
         Category_Text => Category_Text,
         Quantity      => Quantity,
         Min_Stock     => Min_Stock,
         Unit_Price    => Unit_Price,
         Status        => Ignored);
   end Seed_One;

   function Default_First_Item return Item_Record
   with Post => Is_Valid_Item (Default_First_Item'Result)
   is
      Item : Item_Record := Empty_Item;
   begin
      Item.SKU.Length := 7;
      Item.SKU.Data (1 .. 7) := "KB-0001";
      Item.Name.Length := 19;
      Item.Name.Data (1 .. 19) := "Mechanical Keyboard";
      Item.Category.Length := 11;
      Item.Category.Data (1 .. 11) := "Peripherals";
      Item.Quantity := 18;
      Item.Min_Stock := 10;
      Item.Unit_Price := 119_000;
      return Item;
   end Default_First_Item;

   procedure Seed_Sample_Data (Store : out Store_Type) is
      First_Item : constant Item_Record := Default_First_Item;
      First_Stat : Operation_Status;
   begin
      Initialize (Store);
      Add_Item (Store, First_Item, First_Stat);
      pragma Assert (First_Stat = Ok and then Count (Store) = 1);

      Seed_One
        (Store,
         "MS-0002",
         "Wireless Ergonomic Mouse",
         "Peripherals",
         4,
         10,
         68_000);
      Seed_One
        (Store,
         "MN-0003",
         "27-inch 4K IPS Monitor",
         "Displays",
         9,
         5,
         420_000);
      Seed_One
        (Store, "SS-0004", "NVMe PCIe4 SSD 2TB", "Storage", 2, 8, 215_000);
      Seed_One
        (Store,
         "CB-0005",
         "Thunderbolt 4 Cable 2m",
         "Accessories",
         45,
         15,
         39_000);
      Seed_One
        (Store,
         "HB-0006",
         "USB-C 10-in-1 Docking Hub",
         "Accessories",
         6,
         10,
         85_000);
      Seed_One
        (Store,
         "RT-0007",
         "Wi-Fi 6E Dual-Band Router",
         "Networking",
         14,
         5,
         189_000);
      Seed_One
        (Store, "HS-0008", "Noise-Canceling Headset", "Audio", 11, 6, 159_000);
   end Seed_Sample_Data;

   procedure Create_From_Fields
     (Store         : in out Store_Type;
      SKU_Text      : String;
      Name_Text     : String;
      Category_Text : String;
      Quantity      : Quantity_Type;
      Min_Stock     : Quantity_Type;
      Unit_Price    : Unit_Price_Type;
      Status        : out Operation_Status)
   is
      Item  : Item_Record;
      Valid : Boolean;
   begin
      Build_From_Fields
        (SKU_Text      => SKU_Text,
         Name_Text     => Name_Text,
         Category_Text => Category_Text,
         Quantity      => Quantity,
         Min_Stock     => Min_Stock,
         Unit_Price    => Unit_Price,
         Item          => Item,
         Valid         => Valid);

      if not Valid then
         Status := Invalid_Item;
         return;
      end if;

      Add_Item (Store, Item, Status);
   end Create_From_Fields;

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
   is
      Item  : Item_Record;
      Valid : Boolean;
   begin
      Build_From_Fields
        (SKU_Text      => SKU_Text,
         Name_Text     => Name_Text,
         Category_Text => Category_Text,
         Quantity      => Quantity,
         Min_Stock     => Min_Stock,
         Unit_Price    => Unit_Price,
         Item          => Item,
         Valid         => Valid);

      if not Valid then
         Status := Invalid_Item;
         return;
      end if;

      Update_Item (Store, Original_SKU, Item, Status);
   end Update_From_Fields;

   procedure Remove_By_SKU
     (Store  : in out Store_Type;
      SKU    : SKU_String;
      Status : out Operation_Status) is
   begin
      Delete_Item (Store, SKU, Status);
   end Remove_By_SKU;

   procedure Adjust_Stock
     (Store     : in out Store_Type;
      SKU       : SKU_String;
      Delta_Qty : Integer;
      Status    : out Operation_Status) is
   begin
      Adjust_Quantity (Store, SKU, Delta_Qty, Status);
   end Adjust_Stock;

   function Matches_Filter
     (Item : Item_Record; Query : String; Mode : Filter_Mode) return Boolean
   is
      First_Pos : Positive;
      Last_Pos  : Natural;
      Has_Chars : Boolean;
   begin
      if Mode = Low_Stock_Only and then not Is_Low_Stock (Item) then
         return False;
      end if;

      Trim_Query (Query, First_Pos, Last_Pos, Has_Chars);
      if not Has_Chars then
         return True;
      end if;

      declare
         Needle : constant String := Query (First_Pos .. Last_Pos);
      begin
         return
           Contains_Ignore_Case (To_String (Item.SKU), Needle)
           or else Contains_Ignore_Case (To_String (Item.Name), Needle)
           or else Contains_Ignore_Case (To_String (Item.Category), Needle);
      end;
   end Matches_Filter;

   procedure Get_Filtered_Indices
     (Store        : Store_Type;
      Query        : String;
      Mode         : Filter_Mode;
      Indices      : out Index_List;
      Result_Count : out Item_Count)
   is
      Total : constant Item_Count := Count (Store);
   begin
      Indices := [others => 1];
      Result_Count := 0;

      for I in 1 .. Total loop
         pragma Loop_Invariant (Result_Count < I);
         pragma
           Loop_Invariant
             (for all K in 1 .. Result_Count => Indices (K) <= Total);

         if Matches_Filter (Get_At (Store, I), Query, Mode) then
            Result_Count := Result_Count + 1;
            Indices (Result_Count) := I;
         end if;
      end loop;
   end Get_Filtered_Indices;
end Inventory_Service;
