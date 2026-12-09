with Ada.Command_Line;
with Gtk.Main;
with Inventory_Window;

procedure Main is
   function Resolve_Data_Path return String is
      Arg_Count : constant Natural := Ada.Command_Line.Argument_Count;
   begin
      if Arg_Count >= 2 and then Ada.Command_Line.Argument (1) = "--data" then
         return Ada.Command_Line.Argument (2);
      elsif Arg_Count >= 1
        and then Ada.Command_Line.Argument (1)'Length > 0
        and then Ada.Command_Line.Argument (1) (1) /= '-'
      then
         return Ada.Command_Line.Argument (1);
      else
         return "inventory_data.csv";
      end if;
   end Resolve_Data_Path;

   Window : Inventory_Window.Inventory_Window;
begin
   Gtk.Main.Init;
   Inventory_Window.Gtk_New (Window, Resolve_Data_Path);
   Window.Show_All;
   Gtk.Main.Main;
end Main;
