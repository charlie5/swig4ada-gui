package swig4ada_GUI.saved_Options
--
-- Remembers the options which each interface file is given to swig4ada with, from one
-- session of the GUI to the next.
--
-- They are kept in 'swig4ada_gui/options', in the user's configuration folder: a line for
-- each interface file, holding its full name, a tab and its options.
--
is
   function  Options     (of_File : in String) return String;
   --
   -- Empty when none are remembered.

   procedure Options_are (Now     : in String;   for_File : in String);
   --
   -- Any tab or line end among the options becomes a space. A file which has one in its
   -- name is not remembered.

   -- Both raise an exception when the options can not be read or written.


end swig4ada_GUI.saved_Options;
