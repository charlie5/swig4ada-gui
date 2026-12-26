with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Search;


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


   function  Place    (of_File : in String) return Search.Position;
   procedure Place_is (Now     : in Search.Position;   for_File : in String);
   --
   -- Where the editor's cursor was in each interface file when it was last left, by its line
   -- and its column, so that it is opened there again; none (0, 0) where it was not kept or is
   -- damaged. It is kept as the options are, in 'swig4ada_gui/places', as 'line:column'. The
   -- start of the file is not kept, as none means that.


   function  support_Folder    return String;
   --
   -- Where swig4ada's support packages are ('swig.ads' and the others), which the specs of a
   -- binding need, as the user last chose it, or empty when none is remembered. It is kept in
   -- 'swig4ada_gui/support', beside the options.

   procedure support_Folder_is (Now : in String);

   function  projects_Folder   return String;
   --
   -- Where the projects of the support packages are written, which the project of each binding
   -- withs ('Compiler.write_Projects'): '$XDG_DATA_HOME/swig4ada_gui', else
   -- '~/.local/share/swig4ada_gui', as the projects of the bindings need them for good.


   subtype Zoom_Percent is Positive range 50 .. 300;

   function  Zoom    return Zoom_Percent;
   --
   -- How large the text of the editor, the source and the messages is, in percent of that of
   -- the theme, as the user last made it, or 100 when none is remembered or it is damaged or out
   -- of the range. It is kept in 'swig4ada_gui/zoom'.

   procedure Zoom_is (Now : in Zoom_Percent);


   function  only_Chosen    return Boolean;
   --
   -- Whether a draft is to bind the functions of the chosen headers alone, and import each of
   -- the others (Draft.to_Draft), as the user last chose; False where it is not remembered or
   -- is damaged. It is kept in 'swig4ada_gui/drafts', as the line 'only chosen'.

   procedure only_Chosen_is (Now : in Boolean);


   function  pretty_Printing    return Boolean;
   --
   -- Whether what swig4ada writes is to be laid out by the pretty printers of the system
   -- (Pretty), as the user last chose; True where it is not remembered or is damaged, as they
   -- are wanted where they are found. It is kept in 'swig4ada_gui/printing', as the line 'off'.

   procedure pretty_Printing_is (Now : in Boolean);


   type Fraction is delta 0.0001 digits 5 range 0.0 .. 1.0;

   type Layout is
      record
         Width     : Natural  := 0;       -- Of the window, in pixels, or 0 where it is not remembered; as it was
         Height    : Natural  := 0;       -- last, but for while it was maximized.
         Maximized : Boolean  := False;
         Messages  : Fraction := 0.0;     -- How far down its panes the divider is between the editor and the messages,
         Source    : Fraction := 0.0;     -- and how far across between the editor and the source beside it, or 0.0
      end record;                         -- where it is not remembered. A part of the panes, as the window may be
                                          -- maximized only once they are given their size.

   function  Window_Layout    return Layout;
   procedure Window_Layout_is (Now : in Layout);
   --
   -- As the user last left the window. It is kept in 'swig4ada_gui/layout', a line for each part
   -- of it, as 'width 1200' or 'source 0.5': a part which is not there, or is damaged, is not
   -- remembered.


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
