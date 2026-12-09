package body Inventory_Types
  with SPARK_Mode => On
is
   function Is_Control_Char (Ch : Character) return Boolean
   is (Character'Pos (Ch) < 32 or else Character'Pos (Ch) = 127);

   function Is_Valid_SKU_Char (Ch : Character) return Boolean
   is (Character'Pos (Ch) in 33 .. 126);

   procedure Trim_Bounds
     (Raw       : String;
      First_Pos : out Positive;
      Last_Pos  : out Natural;
      Has_Chars : out Boolean)
   with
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
         exit when Raw (Start_Idx) /= ' ';
         if Start_Idx = Raw'Last then
            return;
         end if;
         Start_Idx := Start_Idx + 1;
      end loop;

      End_Idx := Raw'Last;
      loop
         pragma Loop_Invariant (End_Idx in Start_Idx .. Raw'Last);
         exit when Raw (End_Idx) /= ' ';
         exit when End_Idx = Start_Idx;
         End_Idx := End_Idx - 1;
      end loop;

      First_Pos := Start_Idx;
      Last_Pos := End_Idx;
      Has_Chars := True;
   end Trim_Bounds;

   function To_Upper_ASCII (Ch : Character) return Character is
   begin
      if Ch in 'a' .. 'z' then
         return
           Character'Val
             (Character'Pos (Ch) - Character'Pos ('a') + Character'Pos ('A'));
      else
         return Ch;
      end if;
   end To_Upper_ASCII;

   procedure Make_SKU
     (Raw : String; Value : out SKU_String; Valid : out Boolean)
   is
      First_Pos : Positive;
      Last_Pos  : Natural;
      Has_Chars : Boolean;
      Out_Len   : SKU_Length := 0;
   begin
      Value := Empty_SKU;
      Valid := False;

      Trim_Bounds (Raw, First_Pos, Last_Pos, Has_Chars);
      if not Has_Chars then
         return;
      end if;

      for Idx in First_Pos .. Last_Pos loop
         pragma Loop_Invariant (Out_Len <= Max_SKU_Length);
         pragma Loop_Invariant (if Idx > First_Pos then Out_Len > 0);
         if Out_Len = Max_SKU_Length or else not Is_Valid_SKU_Char (Raw (Idx))
         then
            Value := Empty_SKU;
            return;
         end if;

         Out_Len := Out_Len + 1;
         Value.Data (Out_Len) := To_Upper_ASCII (Raw (Idx));
      end loop;

      Value.Length := Out_Len;
      Valid := True;
   end Make_SKU;

   procedure Make_Name
     (Raw : String; Value : out Name_String; Valid : out Boolean)
   is
      First_Pos : Positive;
      Last_Pos  : Natural;
      Has_Chars : Boolean;
      Out_Len   : Name_Length := 0;
   begin
      Value := Empty_Name;
      Valid := False;

      Trim_Bounds (Raw, First_Pos, Last_Pos, Has_Chars);
      if not Has_Chars then
         return;
      end if;

      for Idx in First_Pos .. Last_Pos loop
         pragma Loop_Invariant (Out_Len <= Max_Name_Length);
         pragma Loop_Invariant (if Idx > First_Pos then Out_Len > 0);
         if Out_Len = Max_Name_Length or else Is_Control_Char (Raw (Idx)) then
            Value := Empty_Name;
            return;
         end if;

         Out_Len := Out_Len + 1;
         Value.Data (Out_Len) := Raw (Idx);
      end loop;

      Value.Length := Out_Len;
      Valid := True;
   end Make_Name;

   procedure Make_Category
     (Raw : String; Value : out Category_String; Valid : out Boolean)
   is
      First_Pos : Positive;
      Last_Pos  : Natural;
      Has_Chars : Boolean;
      Out_Len   : Category_Length := 0;
   begin
      Value := Empty_Category;
      Valid := False;

      Trim_Bounds (Raw, First_Pos, Last_Pos, Has_Chars);
      if not Has_Chars then
         return;
      end if;

      for Idx in First_Pos .. Last_Pos loop
         pragma Loop_Invariant (Out_Len <= Max_Category_Length);
         pragma Loop_Invariant (if Idx > First_Pos then Out_Len > 0);
         if Out_Len = Max_Category_Length or else Is_Control_Char (Raw (Idx))
         then
            Value := Empty_Category;
            return;
         end if;

         Out_Len := Out_Len + 1;
         Value.Data (Out_Len) := Raw (Idx);
      end loop;

      Value.Length := Out_Len;
      Valid := True;
   end Make_Category;

   function To_String (Value : SKU_String) return String is
   begin
      return Value.Data (1 .. Value.Length);
   end To_String;

   function To_String (Value : Name_String) return String is
   begin
      return Value.Data (1 .. Value.Length);
   end To_String;

   function To_String (Value : Category_String) return String is
   begin
      return Value.Data (1 .. Value.Length);
   end To_String;
end Inventory_Types;
