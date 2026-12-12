with
     swig4ada_GUI.Filenames;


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


   function  Libraries     (of_File : in String) return String;
   procedure Libraries_are (Now     : in String;   for_File : in String);
   --
   -- Those which the binding of each interface file is linked with to check it ('-lxml2'),
   -- kept as its options are, in 'swig4ada_gui/libraries'.


   function  support_Folder    return String;
   --
   -- Where swig4ada's support packages are ('swig.ads' and the others), which the specs of a
   -- binding need, as the user last chose it, or empty when none is remembered. It is kept in
   -- 'swig4ada_gui/support', beside the options.

   procedure support_Folder_is (Now : in String);


   subtype Zoom_Percent is Positive range 50 .. 300;

   function  Zoom    return Zoom_Percent;
   --
   -- How large the text of the editor, the source and the messages is, in percent of that of
   -- the theme, as the user last made it, or 100 when none is remembered or it is damaged or out
   -- of the range. It is kept in 'swig4ada_gui/zoom'.

   procedure Zoom_is (Now : in Zoom_Percent);


   max_Recent : constant := 10;

   function  recent_Files return Filenames.Vector;
   --
   -- The interface files which were opened or saved last, by their full names, the latest
   -- first, and at most max_Recent of them. They are kept in 'swig4ada_gui/recent', a line
   -- each.

   procedure add_Recent (Name : in String);
   --
   -- Puts the file of the Name first among the recent files, taking it from where it was, and
   -- the last out where there are more than max_Recent. A Name which is not a full one, or
   -- which has a tab or a line end in it, is not kept.


end swig4ada_GUI.saved_Options;
