package swig4ada_GUI.text_File
--
-- Reads and writes a whole text file, byte for byte.
--
is
   function  load (Filename : in String) return String;

   procedure save (Filename : in String;   Text : in String);
   --
   -- Replaces the contents of the file, making it if it does not exist.

   -- Both raise the exceptions of ada.IO_Exceptions.


end swig4ada_GUI.text_File;
