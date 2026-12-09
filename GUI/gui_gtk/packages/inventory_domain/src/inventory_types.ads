package Inventory_Types
  with SPARK_Mode => On
is
   Max_SKU_Length      : constant := 24;
   Max_Name_Length     : constant := 80;
   Max_Category_Length : constant := 40;
   Max_Items           : constant := 256;
   Max_Quantity        : constant := 1_000_000;
   Max_Unit_Price      : constant := 100_000_000;

   subtype Quantity_Type is Natural range 0 .. Max_Quantity;
   subtype Unit_Price_Type is Natural range 0 .. Max_Unit_Price;

   Max_Line_Value     : constant Long_Long_Integer :=
     Long_Long_Integer (Max_Quantity) * Long_Long_Integer (Max_Unit_Price);
   Max_Total_Value    : constant Long_Long_Integer :=
     Long_Long_Integer (Max_Items) * Max_Line_Value;
   Max_Total_Quantity : constant Long_Long_Integer :=
     Long_Long_Integer (Max_Items) * Long_Long_Integer (Max_Quantity);

   subtype Line_Value_Type is Long_Long_Integer range 0 .. Max_Line_Value;
   subtype Total_Value_Type is Long_Long_Integer range 0 .. Max_Total_Value;
   subtype Total_Quantity_Type is
     Long_Long_Integer range 0 .. Max_Total_Quantity;

   subtype SKU_Length is Natural range 0 .. Max_SKU_Length;
   subtype Name_Length is Natural range 0 .. Max_Name_Length;
   subtype Category_Length is Natural range 0 .. Max_Category_Length;

   type SKU_String is record
      Length : SKU_Length := 0;
      Data   : String (1 .. Max_SKU_Length) := [others => ' '];
   end record;

   type Name_String is record
      Length : Name_Length := 0;
      Data   : String (1 .. Max_Name_Length) := [others => ' '];
   end record;

   type Category_String is record
      Length : Category_Length := 0;
      Data   : String (1 .. Max_Category_Length) := [others => ' '];
   end record;

   Empty_SKU      : constant SKU_String :=
     (Length => 0, Data => [others => ' ']);
   Empty_Name     : constant Name_String :=
     (Length => 0, Data => [others => ' ']);
   Empty_Category : constant Category_String :=
     (Length => 0, Data => [others => ' ']);

   type Item_Record is record
      SKU        : SKU_String := Empty_SKU;
      Name       : Name_String := Empty_Name;
      Category   : Category_String := Empty_Category;
      Quantity   : Quantity_Type := 0;
      Min_Stock  : Quantity_Type := 0;
      Unit_Price : Unit_Price_Type := 0;
   end record;

   Empty_Item : constant Item_Record :=
     (SKU        => Empty_SKU,
      Name       => Empty_Name,
      Category   => Empty_Category,
      Quantity   => 0,
      Min_Stock  => 0,
      Unit_Price => 0);

   type Operation_Status is
     (Ok,
      Duplicate_SKU,
      Not_Found,
      Store_Full,
      Invalid_Item,
      Quantity_Out_Of_Range);

   function To_Upper_ASCII (Ch : Character) return Character;

   function Is_Valid_SKU (Value : SKU_String) return Boolean
   is (Value.Length > 0);

   function Is_Valid_Name (Value : Name_String) return Boolean
   is (Value.Length > 0);

   function Is_Valid_Category (Value : Category_String) return Boolean
   is (Value.Length > 0);

   function Is_Valid_Item (Item : Item_Record) return Boolean
   is (Is_Valid_SKU (Item.SKU)
       and then Is_Valid_Name (Item.Name)
       and then Is_Valid_Category (Item.Category));

   function Is_Low_Stock (Item : Item_Record) return Boolean
   is (Item.Quantity < Item.Min_Stock);

   function Line_Value (Item : Item_Record) return Line_Value_Type
   is (Long_Long_Integer (Item.Quantity)
       * Long_Long_Integer (Item.Unit_Price));

   function SKU_Equal (Left, Right : SKU_String) return Boolean
   is (Left = Right);

   procedure Make_SKU
     (Raw : String; Value : out SKU_String; Valid : out Boolean)
   with Post => (if Valid then Is_Valid_SKU (Value) else Value = Empty_SKU);

   procedure Make_Name
     (Raw : String; Value : out Name_String; Valid : out Boolean)
   with Post => (if Valid then Is_Valid_Name (Value) else Value = Empty_Name);

   procedure Make_Category
     (Raw : String; Value : out Category_String; Valid : out Boolean)
   with
     Post =>
       (if Valid then Is_Valid_Category (Value) else Value = Empty_Category);

   function To_String (Value : SKU_String) return String
   with Post => To_String'Result'Length = Value.Length;

   function To_String (Value : Name_String) return String
   with Post => To_String'Result'Length = Value.Length;

   function To_String (Value : Category_String) return String
   with Post => To_String'Result'Length = Value.Length;
end Inventory_Types;
