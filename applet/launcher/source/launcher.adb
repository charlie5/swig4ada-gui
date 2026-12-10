with
     swig4ada_GUI.main_Window,
     gtk.Main,

     ada.Text_IO,
     ada.Characters.latin_1,
     ada.command_Line,
     ada.Exceptions;


procedure launcher
--
-- Starts the GUI, opening the interface file named on the command line, if any.
--
is
   use
        ada.Text_IO,
        ada.command_Line;

begin
   put_Line ("Launching Swig4Ada GUI.");

   gtk.Main.Init;

   if argument_Count >= 1
   then   swig4ada_GUI.main_Window.open (Argument (1));
   else   swig4ada_GUI.main_Window.open;
   end if;

   gtk.Main.Main;

exception
   when E : others =>
      new_Line;
      put_Line ("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
      put_Line ("Swig4Ada GUI ~ Unhandled exception, aborting. Please report the following to developer.");
      put_Line ("_____________________________________________________________________________________________");
      put_Line (ada.Exceptions.exception_Information (E));
      put (ada.Characters.latin_1.ESC & "[1A");   -- Move cursor up.
      put_Line ("_____________________________________________________________________________________________");
      new_Line;
end launcher;
