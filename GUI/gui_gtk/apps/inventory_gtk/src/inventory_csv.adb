with Ada.Directories;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Inventory_Service;
with Inventory_Types;       use Inventory_Types;

package body Inventory_CSV is
   CSV_Header : constant String :=
     "sku,name,category,quantity,min_stock,unit_price";

   type Field_Array is array (1 .. 6) of Unbounded_String;

   function Trim_Spaces (Text : String) return String
   is (Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both));

   function Strip_CR (Line : String) return String is
   begin
      if Line'Length > 0 and then Line (Line'Last) = ASCII.CR then
         return Line (Line'First .. Line'Last - 1);
      else
         return Line;
      end if;
   end Strip_CR;

   function Escape_Field (Text : String) return String is
      Needs_Quotes : Boolean := False;
      Buffer       : Unbounded_String;
   begin
      for Ch of Text loop
         if Ch = ','
           or else Ch = '"'
           or else Ch = ASCII.CR
           or else Ch = ASCII.LF
         then
            Needs_Quotes := True;
            exit;
         end if;
      end loop;

      if not Needs_Quotes then
         return Text;
      end if;

      Append (Buffer, '"');
      for Ch of Text loop
         if Ch = '"' then
            Append (Buffer, """""");
         else
            Append (Buffer, Ch);
         end if;
      end loop;
      Append (Buffer, '"');
      return To_String (Buffer);
   end Escape_Field;

   function Format_Natural (Value : Natural) return String
   is (Trim_Spaces (Natural'Image (Value)));

   procedure Parse_Line
     (Line        : String;
      Fields      : out Field_Array;
      Field_Count : out Natural;
      Valid       : out Boolean)
   is
      Idx       : Positive := Line'First;
      In_Quotes : Boolean := False;
      Current   : Unbounded_String := Null_Unbounded_String;
   begin
      Fields := [others => Null_Unbounded_String];
      Field_Count := 0;
      Valid := False;

      if Line'Length = 0 then
         return;
      end if;

      while Idx <= Line'Last loop
         declare
            Ch : constant Character := Line (Idx);
         begin
            if In_Quotes then
               if Ch = '"' then
                  if Idx < Line'Last and then Line (Idx + 1) = '"' then
                     Append (Current, '"');
                     Idx := Idx + 2;
                  else
                     In_Quotes := False;
                     Idx := Idx + 1;
                  end if;
               else
                  Append (Current, Ch);
                  Idx := Idx + 1;
               end if;
            else
               if Ch = '"' and then Length (Current) = 0 then
                  In_Quotes := True;
                  Idx := Idx + 1;
               elsif Ch = ',' then
                  Field_Count := Field_Count + 1;
                  if Field_Count > Fields'Last then
                     return;
                  end if;
                  Fields (Field_Count) := Current;
                  Current := Null_Unbounded_String;
                  Idx := Idx + 1;
               else
                  Append (Current, Ch);
                  Idx := Idx + 1;
               end if;
            end if;
         end;
      end loop;

      if In_Quotes then
         return;
      end if;

      Field_Count := Field_Count + 1;
      if Field_Count > Fields'Last then
         return;
      end if;

      Fields (Field_Count) := Current;
      Valid := Field_Count = Fields'Last;
   end Parse_Line;

   procedure Parse_Quantity
     (Text : String; Value : out Quantity_Type; Valid : out Boolean)
   is
      Trimmed : constant String := Trim_Spaces (Text);
      Parsed  : Long_Long_Integer;
   begin
      Value := 0;
      Valid := False;

      if Trimmed'Length = 0 then
         return;
      end if;

      Parsed := Long_Long_Integer'Value (Trimmed);
      if Parsed >= 0 and then Parsed <= Long_Long_Integer (Max_Quantity) then
         Value := Quantity_Type (Parsed);
         Valid := True;
      end if;
   exception
      when Constraint_Error =>
         Value := 0;
         Valid := False;
   end Parse_Quantity;

   procedure Parse_Unit_Price
     (Text : String; Value : out Unit_Price_Type; Valid : out Boolean)
   is
      Trimmed : constant String := Trim_Spaces (Text);
      Parsed  : Long_Long_Integer;
   begin
      Value := 0;
      Valid := False;

      if Trimmed'Length = 0 then
         return;
      end if;

      Parsed := Long_Long_Integer'Value (Trimmed);
      if Parsed >= 0 and then Parsed <= Long_Long_Integer (Max_Unit_Price) then
         Value := Unit_Price_Type (Parsed);
         Valid := True;
      end if;
   exception
      when Constraint_Error =>
         Value := 0;
         Valid := False;
   end Parse_Unit_Price;

   function Is_Header_Line (Fields : Field_Array) return Boolean is
      First : constant String := Trim_Spaces (To_String (Fields (1)));
   begin
      if First'Length /= 3 then
         return False;
      end if;
      return
        To_Upper_ASCII (First (First'First)) = 'S'
        and then To_Upper_ASCII (First (First'First + 1)) = 'K'
        and then To_Upper_ASCII (First (First'First + 2)) = 'U';
   end Is_Header_Line;

   procedure Save_To_File
     (Store : Store_Type; Path : String; Success : out Boolean)
   is
      File : Ada.Text_IO.File_Type;
   begin
      Success := False;
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put_Line (File, CSV_Header);

      for I in 1 .. Count (Store) loop
         declare
            Item : constant Item_Record := Get_At (Store, I);
         begin
            Ada.Text_IO.Put_Line
              (File,
               Escape_Field (To_String (Item.SKU))
               & ","
               & Escape_Field (To_String (Item.Name))
               & ","
               & Escape_Field (To_String (Item.Category))
               & ","
               & Format_Natural (Item.Quantity)
               & ","
               & Format_Natural (Item.Min_Stock)
               & ","
               & Format_Natural (Item.Unit_Price));
         end;
      end loop;

      Ada.Text_IO.Close (File);
      Success := True;
   exception
      when others =>
         if Ada.Text_IO.Is_Open (File) then
            Ada.Text_IO.Close (File);
         end if;
         Success := False;
   end Save_To_File;

   procedure Load_From_File
     (Path : String; Store : out Store_Type; Result : out Load_Result)
   is
      File       : Ada.Text_IO.File_Type;
      First_Line : Boolean := True;
   begin
      Initialize (Store);
      Result :=
        (Success      => False,
         File_Found   => False,
         Loaded_Count => 0,
         Skipped_Rows => 0);

      if not Ada.Directories.Exists (Path) then
         return;
      end if;

      Result.File_Found := True;
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);

      while not Ada.Text_IO.End_Of_File (File) loop
         declare
            Raw_Line    : constant String :=
              Strip_CR (Ada.Text_IO.Get_Line (File));
            Trimmed     : constant String := Trim_Spaces (Raw_Line);
            Fields      : Field_Array;
            Field_Count : Natural;
            Parsed_Ok   : Boolean;
            Qty         : Quantity_Type;
            Min_S       : Quantity_Type;
            Price       : Unit_Price_Type;
            Valid_Q     : Boolean;
            Valid_M     : Boolean;
            Valid_P     : Boolean;
            Op_Status   : Operation_Status;
         begin
            if Trimmed'Length > 0 then
               Parse_Line (Raw_Line, Fields, Field_Count, Parsed_Ok);
               if Parsed_Ok
                 and then First_Line
                 and then Is_Header_Line (Fields)
               then
                  First_Line := False;
               else
                  First_Line := False;
                  if not Parsed_Ok then
                     Result.Skipped_Rows := Result.Skipped_Rows + 1;
                  else
                     Parse_Quantity (To_String (Fields (4)), Qty, Valid_Q);
                     Parse_Quantity (To_String (Fields (5)), Min_S, Valid_M);
                     Parse_Unit_Price (To_String (Fields (6)), Price, Valid_P);

                     if Valid_Q and then Valid_M and then Valid_P then
                        Inventory_Service.Create_From_Fields
                          (Store         => Store,
                           SKU_Text      => To_String (Fields (1)),
                           Name_Text     => To_String (Fields (2)),
                           Category_Text => To_String (Fields (3)),
                           Quantity      => Qty,
                           Min_Stock     => Min_S,
                           Unit_Price    => Price,
                           Status        => Op_Status);
                        if Op_Status = Ok then
                           Result.Loaded_Count := Result.Loaded_Count + 1;
                        else
                           Result.Skipped_Rows := Result.Skipped_Rows + 1;
                        end if;
                     else
                        Result.Skipped_Rows := Result.Skipped_Rows + 1;
                     end if;
                  end if;
               end if;
            end if;
         end;
      end loop;

      Ada.Text_IO.Close (File);
      Result.Success := True;
   exception
      when others =>
         if Ada.Text_IO.Is_Open (File) then
            Ada.Text_IO.Close (File);
         end if;
         Result.Success := False;
   end Load_From_File;
end Inventory_CSV;
