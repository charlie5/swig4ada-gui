package swig4ada_GUI.main_Window
--
-- The main window: the tool bar, the editor of the interface file, the messages of
-- swig4ada and the footer, with the file dialogs.
--
is
   procedure open (Filename : in String := "");
   --
   -- Builds and shows the window, opening the interface file when one is given.
   -- Closing the window ends the Gtk main loop.


end swig4ada_GUI.main_Window;
