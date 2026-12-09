with Inventory_Store; use Inventory_Store;

package Inventory_CSV is
   type Load_Result is record
      Success      : Boolean := False;
      File_Found   : Boolean := False;
      Loaded_Count : Natural := 0;
      Skipped_Rows : Natural := 0;
   end record;

   procedure Save_To_File
     (Store : Store_Type; Path : String; Success : out Boolean);

   procedure Load_From_File
     (Path : String; Store : out Store_Type; Result : out Load_Result);
end Inventory_CSV;
