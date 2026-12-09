with Ada.Directories;
with Inventory_CSV;
with Inventory_Service;
with Inventory_Store; use Inventory_Store;
with Inventory_Types; use Inventory_Types;

procedure Test_Inventory_CSV is
   procedure Assert (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         raise Program_Error with Message;
      end if;
   end Assert;

   Test_Path : constant String := "obj/test_inventory_roundtrip.csv";
   Original  : Store_Type;
   Loaded    : Store_Type;
   Status    : Operation_Status;
   Saved     : Boolean;
   Load_Res  : Inventory_CSV.Load_Result;

   --  UTF-8 multibyte Korean bytes constructed via Character'Val so
   --  Latin-1 source formatters never alter test literals.
   UTF8_Name : constant String :=
     [Character'Val (16#EC#),
      Character'Val (16#9E#),
      Character'Val (16#AC#),
      Character'Val (16#EA#),
      Character'Val (16#B3#),
      Character'Val (16#A0#),
      ' ',
      'P',
      'r',
      'o'];
   UTF8_Cat  : constant String :=
     [Character'Val (16#EC#),
      Character'Val (16#A3#),
      Character'Val (16#BC#),
      Character'Val (16#EB#),
      Character'Val (16#B3#),
      Character'Val (16#80#)];
begin
   Initialize (Original);

   --  Include commas, quotes, and UTF-8 bytes to verify escaping & round-trip
   Inventory_Service.Create_From_Fields
     (Store         => Original,
      SKU_Text      => "KB-100",
      Name_Text     => "Pro Keyboard, ""RGB"" Edition",
      Category_Text => "Peripherals, Input",
      Quantity      => 12,
      Min_Stock     => 5,
      Unit_Price    => 135_000,
      Status        => Status);
   Assert (Status = Ok, "Create quoted CSV item failed");

   Inventory_Service.Create_From_Fields
     (Store         => Original,
      SKU_Text      => "KR-200",
      Name_Text     => UTF8_Name,
      Category_Text => UTF8_Cat,
      Quantity      => 2,
      Min_Stock     => 10,
      Unit_Price    => 59_000,
      Status        => Status);
   Assert (Status = Ok, "Create UTF-8 CSV item failed");

   Inventory_CSV.Save_To_File (Original, Test_Path, Saved);
   Assert (Saved, "Save_To_File failed");

   Inventory_CSV.Load_From_File (Test_Path, Loaded, Load_Res);
   Assert
     (Load_Res.Success
      and then Load_Res.File_Found
      and then Load_Res.Loaded_Count = 2
      and then Load_Res.Skipped_Rows = 0,
      "Load_From_File result mismatch");

   Assert (Count (Loaded) = 2, "Loaded store count mismatch");
   Assert
     (To_String (Get_At (Loaded, 1).Name) = "Pro Keyboard, ""RGB"" Edition",
      "Escaped name round-trip mismatch");
   Assert
     (To_String (Get_At (Loaded, 1).Category) = "Peripherals, Input",
      "Escaped category round-trip mismatch");
   Assert
     (To_String (Get_At (Loaded, 2).Name) = UTF8_Name,
      "UTF-8 name round-trip mismatch");
   Assert
     (To_String (Get_At (Loaded, 2).Category) = UTF8_Cat,
      "UTF-8 category round-trip mismatch");
   Assert
     (Get_At (Loaded, 2).Quantity = 2
      and then Get_At (Loaded, 2).Min_Stock = 10
      and then Get_At (Loaded, 2).Unit_Price = 59_000,
      "Numeric round-trip mismatch");

   if Ada.Directories.Exists (Test_Path) then
      Ada.Directories.Delete_File (Test_Path);
   end if;
end Test_Inventory_CSV;
