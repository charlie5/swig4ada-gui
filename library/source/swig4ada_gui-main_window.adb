with
     swig4ada_GUI.Bound,
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Coverage,
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Directive,
     swig4ada_GUI.Draft,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Fix,
     swig4ada_GUI.Generator,
     swig4ada_GUI.Header,
     swig4ada_GUI.History,
     swig4ada_GUI.Macro,
     swig4ada_GUI.Message,
     swig4ada_GUI.Module,
     swig4ada_GUI.pkg_Config,
     swig4ada_GUI.Pretty,
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.saved_Runs,
     swig4ada_GUI.Search,
     swig4ada_GUI.Syntax,
     swig4ada_GUI.text_File,

     gtk.Accel_Group,
     gtk.Adjustment,
     gtk.Box,
     gtk.Button,
     gtk.Cell_Renderer_Text,
     gtk.Check_Button,
     gtk.Combo_Box,
     gtk.Combo_Box_Text,
     gtk.Css_Provider,
     gtk.Dialog,
     gtk.Editable,
     gtk.Entry_Completion,
     gtk.Enums,
     gtk.File_Chooser,
     gtk.File_Chooser_Dialog,
     gtk.File_Filter,
     gtk.GEntry,
     gtk.Label,
     gtk.List_Store,
     gtk.Main,
     gtk.Menu,
     gtk.Menu_Button,
     gtk.Menu_Item,
     gtk.Message_Dialog,
     gtk.Paned,
     gtk.Popover,
     gtk.Scrolled_Window,
     gtk.Search_Entry,
     gtk.Separator_Menu_Item,
     gtk.Style_Context,
     gtk.Style_Provider,
     gtk.Text_Buffer,
     gtk.Text_Iter,
     gtk.Text_Mark,
     gtk.Text_Tag,
     gtk.Text_View,
     gtk.Toggle_Button,
     gtk.Tooltip,
     gtk.Tree_Model,
     gtk.Tree_Selection,
     gtk.Tree_View,
     gtk.Tree_View_Column,
     gtk.Widget,
     gtk.Window,

     gdk.Event,
     gdk.Rectangle,
     gdk.RGBA,
     gdk.Types.Keysyms,

     glib.Error,
     glib.Convert,
     glib.Main,
     glib.Object,
     glib.Properties,
     glib.Unicode,

     pango.Cairo,
     pango.Enums,
     pango.Layout,

     cairo,

     ada.Strings.fixed,
     ada.Strings.unbounded,
     ada.Strings.UTF_Encoding.Strings,

     ada.Calendar,
     ada.Calendar.Formatting,
     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Containers.indefinite_Holders,
     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.Vectors,
     ada.Directories,
     ada.environment_Variables,
     ada.Exceptions,
     ada.IO_Exceptions,
     ada.Unchecked_Deallocation;


package body swig4ada_GUI.main_Window
is
   use
        gtk.Box,
        gtk.Button,
        gtk.GEntry,
        gtk.Label,
        gtk.Text_Buffer,
        gtk.Text_View,
        gtk.Widget,
        gtk.Window,

        ada.Strings.unbounded;


   the_Window      : Gtk_Window;
   front_Window    : Gtk_Window;          -- The one which a dialog is to be over: that above, or a dialog itself.
   undo_Button     : Gtk_Button;
   redo_Button     : Gtk_Button;
   generate_Button : Gtk_Button;
   compile_Button  : Gtk_Button;
   check_Button    : Gtk_Button;
   options_Entry   : Gtk_Entry;
   thicken_Check   : gtk.Check_Button.Gtk_Check_Button;     -- Whether the options have '-thicken', which it puts in and takes out.
   comments_Choice : gtk.Combo_Box_Text.Gtk_Combo_Box_Text;    -- Which comments of the headers they ask for ('-doxygen', '-comments'),
                                                               -- an item for each of Module.Comments, in its order.
   print_Check     : gtk.Check_Button.Gtk_Check_Button;     -- Whether what swig4ada writes is laid out by the pretty printers.
   libraries_Entry : Gtk_Entry;

   thicken_Switch  : constant String  := "-thicken";
   matching_Check  : Boolean          := False;    -- While the check box and the choice of comments are made to match the options,
                                                   -- so as not to change them back.

   the_Text        : Gtk_Text_Buffer;     -- The interface file, as edited.
   text_View       : Gtk_Text_View;
   the_History     : History.item;        -- The edits of the text.
   Recording       : Boolean := True;     -- False while the text is changed other than by the user.
   syntax_Tags     : array (Syntax.Kind) of gtk.Text_Tag.Gtk_Text_Tag;     -- Colour the parts of the text which Syntax finds.
   colour_Pending  : Boolean := False;    -- The text is to be coloured again, before Gtk next draws it.

   find_Bar        : Gtk_Box;             -- Over the editor, while the text is searched.
   find_Entry      : gtk.Search_Entry.Gtk_Search_Entry;
   replace_Entry   : Gtk_Entry;
   case_Check      : gtk.Check_Button.Gtk_Check_Button;
   words_Check     : gtk.Check_Button.Gtk_Check_Button;
   found_Label     : Gtk_Label;           -- Which match is selected, of how many.
   text_Found      : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks each match in view,
   text_Current    : gtk.Text_Tag.Gtk_Text_Tag;     -- and the one which the search is at, in the text and the source, which share them,
   message_Found   : gtk.Text_Tag.Gtk_Text_Tag;     -- and so in the messages, which have tags of their own,
   message_Current : gtk.Text_Tag.Gtk_Text_Tag;
   the_Matches     : Search.Match_Vector;           -- which are these, while the bar is shown.

   found_Colour    : constant gdk.RGBA.Gdk_RGBA := (Red => 1.0, Green => 0.8, Blue => 0.0, Alpha => 0.35);     -- Amber, which shows on a light theme and on a dark,
   current_Colour  : constant gdk.RGBA.Gdk_RGBA := (Red => 1.0, Green => 0.5, Blue => 0.0, Alpha => 0.6);      -- and a stronger orange.

   marked_First    : Natural := 0;        -- The span whose matches are marked, by offsets: those of the lines
   marked_Last     : Natural := 0;        -- which were in view when it was last scrolled, and of those around.
   wrap_Note       : unbounded_String;    -- Tells that the match selected was found by going round from the end, or from the start.
   found_First     : Natural := 0;        -- Where the search goes on from: the match last selected, or what the user selected,
   found_Last      : Natural := 0;        -- by the offsets of its start and of its end.
   find_Pending    : Boolean := False;    -- The messages are to be searched again, as they have changed,
   found_Pending   : Boolean := False;    -- or their matches in view marked, once Gtk has laid them out.

   type Searchable is (in_Text, in_Source, in_Messages);
   Searched        : Searchable := in_Text;     -- Which of them the find bar searches: that which had the focus last.

   zoom_Style      : gtk.Css_Provider.Gtk_Css_Provider;     -- Makes the text of the views as large as the Zoom, in percent of that of the theme.
   the_Zoom        : saved_Options.Zoom_Percent := 100;
   zoom_Scrolled   : glib.Gdouble := 0.0;                    -- How far the wheel has turned with Ctrl held, less the steps zoomed by.

   recent_Button   : gtk.Menu_Button.Gtk_Menu_Button;     -- Whose menu has the interface files opened or saved before.
   replace_Button  : Gtk_Button;          -- Which, as what is replaced, are of no use but in the text.
   all_Button      : Gtk_Button;

   messages_Panes  : gtk.Paned.Gtk_Paned;           -- The editor, and the messages under it.
   source_Panes    : gtk.Paned.Gtk_Paned;           -- The editor, and beside it,
   source_Box      : Gtk_Box;                       -- while a source file is shown,
   source_Label    : Gtk_Label;                     -- its name,
   source_View     : Gtk_Text_View;                 -- and its text.
   the_Source      : Gtk_Text_Buffer;               -- A header, or another file which a message is about, as read. It shares the tags of the text.
   source_Filename : unbounded_String;              -- Its absolute name,
   source_Time     : ada.Calendar.Time;             -- and when it was last written, as it was read,
   source_Size     : ada.Directories.File_Size := 0;     -- and its size.
   source_Offset   : Integer := -1;                 -- Where in it the menu is asked for, or -1 when that is at its cursor.
   source_Uses     : Declaration.Use_Vector;        -- What it declares, for the names which directives are put in for,
   uses_Read       : Boolean := False;              -- once that has been read.
   warned_Tag      : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks each line of the source which a message of the latest run is about,
   warns_Pending   : Boolean := False;              -- which are to be marked again once idle, as the messages have changed.
   line_Tag        : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks the line of the source which is gone to,
   source_Line     : Natural := 0;                  -- which is this, or zero for none.
   line_Start      : gtk.Text_Mark.Gtk_Text_Mark;   -- Of the line of the source's cursor, which it is scrolled to.
   ignored_Tag     : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks a name of the source which an '%ignore' of the interface file leaves out,
   acted_Tag       : gtk.Text_Tag.Gtk_Text_Tag;     -- and one which another of its directives acts on.
   unseen_Tag      : gtk.Text_Tag.Gtk_Text_Tag;     -- Dims the lines of the source which swig4ada does not see.
   swig_Library    : unbounded_String;    -- Where swig4ada has its library, empty when it can not tell,
   library_Asked   : Boolean := False;    -- once it has been asked.

   the_Messages    : Gtk_Text_Buffer;     -- What swig4ada put out in its latest run.
   messages_View   : Gtk_Text_View;
   messages_End    : gtk.Text_Mark.Gtk_Text_Mark;
   place_Tag       : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks the place in a source file which a message is about.
   progress_Tag    : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks the lines which only tell how far swig4ada has got.
   fresh_Tag       : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks the warnings which the run before did not give,
   listed_Tag      : gtk.Text_Tag.Gtk_Text_Tag;     -- and the lines which list the subprograms which the latest run lost or gained, as against the run before.

   status_Label    : Gtk_Label;
   cursor_Label    : Gtk_Label;

   the_Filename    : unbounded_String;    -- The full name of the interface file, empty until it has one.
   disk_Text       : unbounded_String;    -- The file as it was last read or written here, or seen and kept from,
   disk_Time       : ada.Calendar.Time         := ada.Calendar.Time_Of (1901, 1, 1);     -- when it was written then,
   disk_Size       : ada.Directories.File_Size := 0;                                       -- and its size, so that a change by another program is seen.
   checking_Disk   : Boolean := False;    -- While the user is asked whether to read it again.
   suggested_Name  : unbounded_String := to_unbounded_String ("untitled.i");     -- While it has none.
   header_Folder   : unbounded_String := to_unbounded_String ("/usr/include");   -- Where headers were last chosen.

   the_Modules     : Module.Vector;       -- Those to be imported by the interface file being drafted.
   modules_Label   : Gtk_Label;
   header_Dialog   : gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;     -- That which the headers to draft from are chosen in, while it runs,
   package_Entry   : gtk.GEntry.Gtk_Entry;                                 -- with the name of a package to draft from in place of them,
   chosen_Package  : unbounded_String;                                     -- which is that chosen, else empty.
   module_Folder   : unbounded_String;    -- Where modules were last chosen, empty until they have been.

   the_Generator   : Generator.item;
   run_Folder      : unbounded_String;    -- Where swig4ada was last run,
   run_Filename    : unbounded_String;    -- and on what,
   run_Options     : unbounded_String;    -- and how,
   run_Libraries   : unbounded_String;    -- and with which libraries to link what it writes,
   run_Start       : ada.Calendar.Time;   -- and when,
   run_Output      : unbounded_String;    -- and all that it put out.
   part_Line       : unbounded_String;    -- A line of the messages whose end has not yet come.

   package Tally_Maps is new ada.Containers.indefinite_ordered_Maps (String, Message.Tally,
                                                                     "=" => Message."=");
   run_Tallies     : Tally_Maps.Map;      -- Of the latest run on each interface file which succeeded in the session, to compare the next with (saved_Runs keeps them for the next session),
   run_Note        : unbounded_String;    -- and what the latest run gave, as against it, empty when the run failed.

   package Bound_Maps is new ada.Containers.indefinite_ordered_Maps (String, Bound.Set,
                                                                     "=" => Bound."=");
   run_Bound       : Bound_Maps.Map;      -- The subprograms of the specs of the latest such run on each interface file,
   bound_Note      : unbounded_String;    -- and how the latest run changed them, empty when it failed or its specs are not found.
   unbound_Note    : unbounded_String;    -- What the binding of the latest run lacks of its headers (Coverage.Note), empty when it is not known.

   generated_Note  : unbounded_String;    -- What to tell of the latest run of swig4ada, once what it wrote is laid out.
   print_Output    : unbounded_String;    -- What the pretty printers put out,
   print_Compiles  : Boolean := False;    -- and whether the binding is to be compiled once they end.

   compile_After   : Boolean := False;    -- The binding is to be compiled once it is generated,
   the_Plan        : Compiler.Plan;       -- by this plan.
   the_Step        : Compiler.Step;       -- That which is running.
   compile_Output  : unbounded_String;    -- What the steps have put out.
   compile_Failed  : Boolean := False;    -- Whether any has failed.
   wrapper_Failed  : Boolean := False;    -- Whether the wrapper did not compile, so is not linked.

   the_Context     : Fix.Context;         -- For dealing with the messages of that run,
   has_Context     : Boolean := False;    -- once a menu has been asked for on one of them.
   menu_Offset     : Integer := -1;       -- Where in the messages the menu is asked for, or -1 when that is at their cursor.
   press_Offset    : Integer := -1;       -- Where in them the left button was last pressed, or -1 when that was beside their text.
   text_Offset     : Integer := -1;       -- Where in the text the menu is asked for, or -1 when that is at its cursor.

   sure_Changes    : Directive.change_Vectors.Vector;     -- Of the names which the latest check found no header to declare, those which have but one near name, to change them to,
   gone_Changes    : Directive.change_Vectors.Vector;     -- and those which have none, whose directives may be removed,
   renamed_Changes : Directive.change_Vectors.Vector;     -- and of those which it found declared, those which a macro renames after the directive, to the name which swig4ada sees.


   type fix_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         the_Fix : Fix.Item;
      end record;

   type fix_Item is access all fix_Item_Record'Class;


   type name_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Name : unbounded_String;     -- That which a directive acts on, but which no header declares,
         Line : Positive;             -- the line which the directive began on when the names were checked,
         To   : unbounded_String;     -- and a name near it which a header declares, to change it to, or "" to remove the directive.
      end record;

   type name_Item is access all name_Item_Record'Class;


   type directive_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         the_Directive : Directive.Item;
         Offset        : Integer;               -- Where in the text it goes, or -1 for at the cursor.
         is_Named      : Boolean := False;      -- It is put in with this name, from the source, rather than with that of the text at the Offset.
         Name          : unbounded_String;
      end record;

   type directive_Item is access all directive_Item_Record'Class;


   type source_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Filename : unbounded_String;     -- The absolute name of the file to show.
      end record;

   type source_Item is access all source_Item_Record'Class;


   type switch_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Line : glib.Gint;     -- That of the text, from zero, whose '%include' is changed to an '%import', or the '%import' to an '%include'.
      end record;

   type switch_Item is access all switch_Item_Record'Class;


   type line_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Line : Positive;              -- Of the source, which a declaration begins at,
         Name : unbounded_String;      -- and the name which it declares.
      end record;

   type line_Item is access all line_Item_Record'Class;


   type acting_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Name : unbounded_String;     -- That which a directive of the interface file acts on,
         Line : Positive;             -- and the line which the directive began on, as the menu was made.
      end record;

   type acting_Item is access all acting_Item_Record'Class;


   type message_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Line : glib.Gint;     -- That of the messages, from zero, which the item goes to.
      end record;

   type message_Item is access all message_Item_Record'Class;


   type source_Place is
      record
         Cursor : Natural;     -- The offset of the source's cursor,
         Line   : Natural;     -- and the line which is marked, or zero for none.
      end record;

   package source_Place_Vectors is new ada.Containers.Vectors (Positive, source_Place);

   source_Trail : source_Place_Vectors.Vector;     -- Where each declaration was gone to from, the latest last, for Alt+Left.


   type known_Header is
      record
         Time     : ada.Calendar.Time;           -- When the file had last been written, as it was read,
         Text     : unbounded_String;            -- its text, as the source shows it,
         Plain    : unbounded_String;            -- that less its comments,
         the_Uses : Declaration.Use_Vector;      -- and what it declares.
      end record;

   package Header_Maps is new ada.Containers.indefinite_ordered_Maps (String, known_Header);

   known_Headers : Header_Maps.Map;     -- By their absolute names, those which have been looked in for a name of the interface file.


   type source_Mark is
      record
         First : Natural;                       -- Where in the source a marked name is, by offset,
         Last  : Natural;                       -- and where it ends, after its last character.
         Kind  : Directive.named_Kind;          -- Of the directive which acts on it,
         Name  : unbounded_String;              -- the name which that has,
         Line  : Positive;                      -- and the line of the interface file which it began on, when the source was marked.
      end record;

   package source_Mark_Vectors is new ada.Containers.Vectors (Positive, source_Mark);

   package Line_Maps is new ada.Containers.indefinite_ordered_Maps (String, Declaration.line_Vectors.Vector,
                                                                    "<", Declaration.line_Vectors."=");

   package Class_Maps is new ada.Containers.indefinite_ordered_Maps (String, Filenames.Vector,
                                                                     "<", Filenames.Vectors."=");

   source_Marks    : source_Mark_Vectors.Vector;     -- Of the names of the source which the directives act on,
   marked_Lines    : Line_Maps.Map;                  -- the lines of the source which have each of those names, as the lookup finds it,
   marked_Names    : Macro.Name_Maps.Map;            -- the name which it finds, where a macro renames that to the directive's,
   derived_Classes : Class_Maps.Map;                 -- the classes which the headers derive from each class, for the names of its members,
   marks_Headers   : unbounded_String;               -- the headers which the interface file bound, for those lines,
   marks_Signature : unbounded_String;               -- and those with the names, as 'IGNORE foo|', so that the marks are made again only when they change.
   marks_Pending   : Boolean := False;               -- They are to be made once idle.

   package Unseen_Holders is new ada.Containers.indefinite_Holders (Header.Unseen_Lines, Header."=");

   source_Unseen : Unseen_Holders.Holder;     -- Of each line of the source, the part which swig4ada does not see that it is within, as it was dimmed,
   unseen_Ahead  : Header.Known_Macros;       -- given the macros which may be defined ahead of it,
   unseen_CPP    : Boolean := False;          -- in a module of C++ or not,
   unseen_Found  : Boolean := False;          -- where the interface file comes to it,
   unseen_Done   : Boolean := False;          -- since the source was shown, so that it is dimmed anew only when those change.


   type acted_Site is
      record
         Filename : unbounded_String;     -- The absolute name of a header,
         Line     : Positive;             -- a line of it which has what a directive acts on,
         Derived  : Boolean;              -- as the same member of a class derived from that which the directive names.
      end record;

   package acted_Site_Vectors is new ada.Containers.Vectors (Positive, acted_Site);

   note_Timer  : glib.Main.G_Source_Id := glib.Main.No_Source_Id;     -- Of the note of the directive whose name the cursor rests on, while it is to come,
   noted_Key   : unbounded_String;                                    -- the name and the line of the directive which it is of, or empty for none,
   note_Shown  : unbounded_String;                                    -- and what the status was given, which it is cleared of as the cursor leaves, unless it shows another.
   note_Held   : Boolean := False;                                    -- The next note is not to be given, as the status tells of an edit which put the cursor on a name.
   acted_Key   : unbounded_String;                                    -- Of the directive which F12 goes to the places of,
   acted_Sites : acted_Site_Vectors.Vector;                           -- those places,
   acted_Index : Natural := 0;                                        -- and the one which it went to last.

   same_Tag    : gtk.Text_Tag.Gtk_Text_Tag;                           -- Marks each place of the name at the editor's cursor,
   same_Timer  : glib.Main.G_Source_Id := glib.Main.No_Source_Id;     -- once the cursor rests.

   bracket_Tag      : gtk.Text_Tag.Gtk_Text_Tag;     -- Marks the bracket at the cursor of the editor or the source and that which it pairs with,
   unpaired_Tag     : gtk.Text_Tag.Gtk_Text_Tag;     -- or it alone, where it has none.
   brackets_Pending : Boolean := False;              -- They are to be marked again, before Gtk next draws the text.
   text_Brackets    : Syntax.Bracket_Vector;         -- Those of the editor, by the number of each character, from 1, as Gtk counts them,
   source_Brackets  : Syntax.Bracket_Vector;         -- and of the source, as apply_Syntax read them.


   type declaration_Item_Record is new gtk.Menu_Item.Gtk_Menu_Item_Record with
      record
         Filename : unbounded_String;     -- The absolute name of the header which has the name,
         Line     : Positive;             -- the line which has it,
         Name     : unbounded_String;     -- the name, as the header has it,
         Note     : unbounded_String;     -- and what the status is to tell, once it is shown.
      end record;

   type declaration_Item is access all declaration_Item_Record'Class;



   -----------
   --- Display
   --

   procedure show_Status (Message : in String)
   --
   -- Whole in its tooltip, as the status is cut short where it is wider than the window.
   --
   is
   begin
      status_Label.Set_Text         (Message);
      status_Label.Set_Tooltip_Text (Message);
   end show_Status;



   function short_Name return String
   is
   begin
      if the_Filename = ""
      then   return "Untitled";
      else   return ada.Directories.simple_Name (to_String (the_Filename));
      end if;
   end short_Name;



   procedure show_Title
   is
      Mark : constant String := (if the_Text.Get_Modified then "*" else "");
   begin
      the_Window.Set_Title (Mark & short_Name & " - Swig4Ada GUI");
   end show_Title;



   procedure show_Cursor
   is
      use
           gtk.Text_Iter,
           ada.Strings,
           ada.Strings.fixed;

      use type glib.Gint;

      Cursor : Gtk_Text_Iter;
   begin
      the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);

      cursor_Label.Set_Text (  "Line "     & trim (glib.Gint'Image (Get_Line        (Cursor) + 1), Left)
                             & ", column " & trim (glib.Gint'Image (Get_Line_Offset (Cursor) + 1), Left));
   end show_Cursor;



   procedure show_History
   --
   -- Enables the undo and redo buttons, when there is something to undo or redo.
   --
   is
   begin
      undo_Button.Set_Sensitive (the_History.can_Undo);
      redo_Button.Set_Sensitive (the_History.can_Redo);
   end show_History;



   procedure put_Cursor (View : in Gtk_Text_View;   Goal : in Search.Position)
   --
   -- Puts the cursor of the View at the line and the column of the Goal, which is not none, and
   -- scrolls to the line. A line or a column past the last is taken for the last.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Buffer   : constant Gtk_Text_Buffer := View.Get_Buffer;
      Line     : constant glib.Gint       := glib.Gint (Natural'Min (Goal.Line, Natural (Buffer.Get_Line_Count)));
      Site     :          Gtk_Text_Iter;
      line_End :          Gtk_Text_Iter;
      Moved    :          Boolean;
   begin
      Buffer.Get_Iter_At_Line (Site, Line - 1);
      line_End := Site;

      if not Ends_Line (line_End)
      then
         Forward_To_Line_End (line_End, Moved);
      end if;

      if Goal.Column > 1
      then
         Set_Line_Offset (Site, glib.Gint (Natural'Min (Goal.Column - 1, Natural (Get_Line_Offset (line_End)))));
      end if;

      declare
         use type gtk.Text_Mark.Gtk_Text_Mark;

         line_Start : Gtk_Text_Iter                := Site;
         Goal_Mark  : gtk.Text_Mark.Gtk_Text_Mark := Buffer.Get_Mark ("go to line");
      begin
         Set_Line_Offset (line_Start, 0);

         if Goal_Mark = null
         then
            Goal_Mark := Buffer.Create_Mark ("go to line", line_Start);
         else
            Buffer.Move_Mark (Goal_Mark, line_Start);
         end if;

         Buffer.Place_Cursor (Site);
         View.Scroll_To_Mark (Goal_Mark, Within_Margin => 0.0,     -- Once Gtk has laid the text out, as it may not have yet. The start of
                                         Use_Align     => True,    -- the line, so that it is not scrolled across to the column.
                                         Xalign        => 0.0,
                                         Yalign        => 0.3);
      end;
   end put_Cursor;



   procedure reveal_Cursor
   is
   begin
      text_View.Scroll_To_Mark (the_Text.Get_Insert, Within_Margin => 0.1,
                                                     Use_Align     => False,
                                                     Xalign        => 0.0,
                                                     Yalign        => 0.0);
      text_View.Grab_Focus;
   end reveal_Cursor;



   ----------------
   --- Line numbers
   --
   -- Each line of the editor and of the source is numbered in a margin on its left, as the
   -- messages tell of lines by number. GTK 3 has no such margin but GtkSourceView's, so the
   -- numbers are drawn in the left border window of the view, as Gtk draws that.
   --

   number_Gap : constant glib.Gint := 6;     -- Pixels on each side of a number.


   procedure fit_Numbers (View : in Gtk_Text_View)
   --
   -- Makes the margin as wide as the numbers of the View's lines need, as how many digits they
   -- have changes.
   --
   is
      use type glib.Gint;

      Count   : constant String                    := ada.Strings.fixed.trim (glib.Gint'Image (View.Get_Buffer.Get_Line_Count), ada.Strings.Left);
      Layout  : constant pango.Layout.Pango_Layout := View.Create_Pango_Layout ([Count'Range => '0']);
      Width   :          glib.Gint;
      Ignored :          glib.Gint;
   begin
      Layout.Get_Pixel_Size (Width, Ignored);
      Layout.Unref;

      if View.Get_Border_Window_Size (gtk.Enums.Text_Window_Left) /= Width + 2 * number_Gap
      then
         View.Set_Border_Window_Size (gtk.Enums.Text_Window_Left, Width + 2 * number_Gap);
      end if;
   end fit_Numbers;



   function on_numbers_Draw (Self : access Gtk_Widget_Record'Class;
                             Cr   : cairo.Cairo_Context) return Boolean
   --
   -- Of the editor or the source, after Gtk has drawn it: numbers the lines in view, at the
   -- right of the margin, in the colour of the text, but fainter. False is returned, so that
   -- the drawing goes on.
   --
   is
      use type glib.Gint,
               gdk.Gdk_Window;

      View   : constant Gtk_Text_View  := Gtk_Text_View (Self);
      Margin : constant gdk.Gdk_Window := View.Get_Window (gtk.Enums.Text_Window_Left);
   begin
      if        Margin = null
        or else not gtk.Widget.Should_Draw_Window (Cr, Margin)
      then
         return False;
      end if;

      declare
         Width   : constant glib.Gint                 := View.Get_Border_Window_Size (gtk.Enums.Text_Window_Left);
         Last    : constant glib.Gint                 := View.Get_Buffer.Get_Line_Count - 1;
         Layout  : constant pango.Layout.Pango_Layout := View.Create_Pango_Layout;
         Visible :          gdk.Rectangle.Gdk_Rectangle;
         Ink     :          gdk.RGBA.Gdk_RGBA;
         Iter    :          gtk.Text_Iter.Gtk_Text_Iter;
         Top     :          glib.Gint;
         Line    :          glib.Gint;
      begin
         cairo.Save (Cr);
         gtk.Widget.Transform_To_Window (Cr, View, Margin);

         gtk.Style_Context.Get_Style_Context (View).Get_Color (gtk.Enums.Gtk_State_Flag_Normal, Ink);
         cairo.Set_Source_Rgba (Cr, Ink.Red, Ink.Green, Ink.Blue, 0.45);

         View.Get_Visible_Rect (Visible);
         View.Get_Line_At_Y    (Iter, Visible.Y, Top);
         Line := gtk.Text_Iter.Get_Line (Iter);

         while Line <= Last
         loop
            declare
               Number   : constant String := ada.Strings.fixed.trim (glib.Gint'Image (Line + 1), ada.Strings.Left);
               Y        :          glib.Gint;     -- Of the top of the line, in the buffer,
               Height   :          glib.Gint;
               Ignored  :          glib.Gint;
               Window_Y :          glib.Gint;     -- and in the margin.
               Wide     :          glib.Gint;     -- The number's width.
            begin
               View.Get_Buffer.Get_Iter_At_Line (Iter, Line);
               View.Get_Line_Yrange (Iter, Y, Height);

               exit when Y > Visible.Y + Visible.Height;

               View.Buffer_To_Window_Coords (gtk.Enums.Text_Window_Left, 0, Y, Ignored, Window_Y);

               Layout.Set_Text       (Number);
               Layout.Get_Pixel_Size (Wide, Ignored);

               cairo.Move_To (Cr, glib.Gdouble (Width - number_Gap - Wide),
                                  glib.Gdouble (Window_Y));
               pango.Cairo.Show_Layout (Cr, Layout);
            end;

            Line := Line + 1;
         end loop;

         Layout.Unref;
         cairo.Restore (Cr);
      end;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to number the lines: " & ada.Exceptions.exception_Message (E));
         return False;
   end on_numbers_Draw;



   function is_UTF_8 (Text : in String) return Boolean
   is
      Valid   : Boolean;
      Ignored : Natural;
   begin
      glib.Unicode.UTF8_Validate (Text, Valid, Invalid_Pos => Ignored);
      return Valid;
   end is_UTF_8;



   function to_UTF_8 (Text : in String) return String
   is
   begin
      if is_UTF_8 (Text)
      then   return Text;
      else   return ada.Strings.UTF_Encoding.Strings.encode (Text);     -- Taken to be latin 1.
      end if;
   end to_UTF_8;



   function scroll_Messages return Boolean
   --
   -- Shows the end of the messages, or what is selected of them, such as the warning which was
   -- gone to. False is returned, so as to be called but once.
   --
   is
   begin
      messages_View.Scroll_To_Mark ((if the_Messages.Get_Has_Selection then the_Messages.Get_Insert
                                                                        else messages_End),
                                    Within_Margin => 0.0,
                                    Use_Align     => False,
                                    Xalign        => 0.0,
                                    Yalign        => 0.0);
      return False;
   end scroll_Messages;



   procedure add_Message (Text : in String;   Progress : in Boolean := False)
   --
   -- The Text may be of several lines. Those which only tell how far a run has got are hidden
   -- with the progress of swig4ada: all of them where Progress is True.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      the_End : Gtk_Text_Iter;
      First   : Positive := Text'First;
      Last    : Natural;
      Scroll  : glib.Main.G_Source_Id;
      pragma Unreferenced (Scroll);
   begin
      the_Messages.Get_End_Iter (the_End);

      while First <= Text'Last
      loop
         Last := ada.Strings.fixed.Index (Text, [1 => ada.Characters.latin_1.LF], From => First);

         if Last = 0
         then
            Last := Text'Last;
         end if;

         declare
            Line  : String renames Text (First .. (if Text (Last) = ada.Characters.latin_1.LF then Last - 1 else Last));
            Rest  : constant Positive  := First + Message.Place_of (Line).Length;
            Start : constant glib.Gint := Get_Offset (the_End);
         begin
            the_Messages.Insert_With_Tags (the_End, to_UTF_8 (Text (First .. Rest - 1)), place_Tag);
            the_Messages.Insert           (the_End, to_UTF_8 (Text (Rest  .. Last)));

            if Progress or else Message.is_Progress (Line)
            then
               declare
                  line_Start : Gtk_Text_Iter;
               begin
                  the_Messages.Get_Iter_At_Offset (line_Start, Start);
                  the_Messages.Apply_Tag          (progress_Tag, line_Start, the_End);     -- With its end of line, so that none is left when it is hidden.
                  the_Messages.Get_End_Iter       (the_End);
               end;
            end if;
         end;

         First := Last + 1;
      end loop;

      Scroll := glib.Main.Idle_Add (scroll_Messages'Access);     -- Left until idle, as Gtk has yet to lay the text out.
   end add_Message;



   function message_At (Site : in gtk.Text_Iter.Gtk_Text_Iter) return String
   --
   -- The line of the messages.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter := Site;
      the_End : Gtk_Text_Iter := Site;
      Ignored : Boolean;
   begin
      Set_Line_Offset (Start, 0);

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Ignored);
      end if;

      return the_Messages.Get_Text (Start, the_End);
   end message_At;



   procedure select_Message (Line : in glib.Gint)
   --
   -- Selects the Line of the messages, from zero, with the cursor at its start, for the menu,
   -- and scrolls them to it.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      the_Messages.Get_Iter_At_Line (Start, Line);
      the_End := Start;

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Ignored);
      end if;

      the_Messages.Select_Range (Ins => Start, Bound => the_End);

      messages_View.Scroll_To_Mark (the_Messages.Get_Insert, Within_Margin => 0.1,
                                                             Use_Align     => False,
                                                             Xalign        => 0.0,
                                                             Yalign        => 0.0);
   end select_Message;



   procedure go_to_Warning (Forward : in Boolean)
   --
   -- Selects the next warning of the messages after that which is selected, or the one before
   -- it, going round at their ends. A warning here is any line but those of progress, so the
   -- errors are among them, and those which list the subprograms which are lost or gained, as
   -- nothing is offered for them.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Lines   : constant glib.Gint := the_Messages.Get_Line_Count;
      Cursor  :          Gtk_Text_Iter;
      Current :          glib.Gint;
      Found   :          glib.Gint := -1;
      Order   :          Natural   := 0;
      Total   :          Natural   := 0;


      function is_Warning (Line : in glib.Gint) return Boolean
      is
         Start : Gtk_Text_Iter;
      begin
         the_Messages.Get_Iter_At_Line (Start, Line);
         return         not Is_End  (Start)
                and then not Has_Tag (Start, progress_Tag)
                and then not Has_Tag (Start, listed_Tag);
      end is_Warning;

   begin
      the_Messages.Get_Iter_At_Mark (Cursor, the_Messages.Get_Insert);
      Current := Get_Line (Cursor);

      if not the_Messages.Get_Has_Selection     -- No warning has been gone to, so the line of the cursor may be the one.
      then
         Current := (if Forward then Current - 1 else Current + 1);
      end if;

      for Step in 1 .. Lines
      loop
         declare
            Line : constant glib.Gint := (if Forward then Current + Step else Current - Step) mod Lines;
         begin
            if is_Warning (Line)
            then
               Found := Line;
               exit;
            end if;
         end;
      end loop;

      if Found < 0
      then
         show_Status ("There are no warnings.");
         return;
      end if;

      for Line in 0 .. Lines - 1
      loop
         if is_Warning (Line)
         then
            Total := Total + 1;

            if Line <= Found
            then
               Order := Order + 1;
            end if;
         end if;
      end loop;

      select_Message (Found);
      messages_View.Grab_Focus;

      show_Status (  "Warning" & Order'Image & " of" & Total'Image
                   & ". Right click it, or press Shift+F10, for what may be done about it.");
   end go_to_Warning;



   -----------
   --- Dialogs
   --

   function agreed (Question : in String) return Boolean
   is
      use
           gtk.Dialog,
           gtk.Message_Dialog;

      Dialog   : Gtk_Message_Dialog;
      Response : Gtk_Response_Type;
   begin
      Gtk_New (Dialog,
               Parent   => front_Window,
               Flags    => Modal,
               The_Type => Message_Question,
               Buttons  => Buttons_Yes_No,
               Message  => Question);

      Response := Dialog.Run;
      Dialog.Destroy;

      return Response = Gtk_Response_Yes;
   end agreed;



   procedure show_Error (Message : in String)
   is
      use
           gtk.Dialog,
           gtk.Message_Dialog;

      Dialog   : Gtk_Message_Dialog;
      Response : Gtk_Response_Type;
      pragma Unreferenced (Response);
   begin
      Gtk_New (Dialog,
               Parent   => front_Window,
               Flags    => Modal,
               The_Type => Message_Error,
               Buttons  => Buttons_OK,
               Message  => Message);

      Response := Dialog.Run;
      Dialog.Destroy;
   end show_Error;



   function may_discard_Edits return Boolean
   --
   -- True when there are no unsaved edits, or the user agrees to lose them.
   --
   is
   begin
      return         not the_Text.Get_Modified
             or else agreed ("'" & short_Name & "' has unsaved edits. Discard them?");
   end may_discard_Edits;



   procedure add_Filter (Dialog   : in gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;
                         Name     : in String;
                         Patterns : in Filenames.Vector)
   is
      use
           gtk.File_Chooser_Dialog,
           gtk.File_Filter;

      Filter : Gtk_File_Filter;
   begin
      Gtk_New (Filter);
      Filter.Set_Name (Name);

      for Each of Patterns
      loop
         Filter.Add_Pattern (Each);
      end loop;

      gtk.File_Chooser.Add_Filter (+Dialog, Filter);
   end add_Filter;



   procedure open_Chooser (Dialog :    out gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;
                           Title  : in     String;
                           Button : in     String;
                           Action : in     gtk.File_Chooser.Gtk_File_Chooser_Action)
   is
      use gtk.Dialog;

      Widget : Gtk_Widget;
      pragma Unreferenced (Widget);
   begin
      gtk.File_Chooser_Dialog.Gtk_New (Dialog, Title, front_Window, Action);

      Widget := Dialog.Add_Button ("Cancel", Gtk_Response_Cancel);
      Widget := Dialog.Add_Button (Button,   Gtk_Response_Accept);

      Dialog.Set_Default_Response (Gtk_Response_Accept);
   end open_Chooser;



   function chosen_File (Title  : in String;
                         Button : in String;
                         Action : in gtk.File_Chooser.Gtk_File_Chooser_Action) return String
   --
   -- The file which the user picks, or "" when the dialog is cancelled.
   --
   is
      use
           gtk.Dialog,
           gtk.File_Chooser,
           gtk.File_Chooser_Dialog;

      Dialog  : Gtk_File_Chooser_Dialog;
      Success : Boolean;
      pragma Unreferenced (Success);
   begin
      open_Chooser (Dialog, Title, Button, Action);
      Set_Do_Overwrite_Confirmation (+Dialog, True);

      add_Filter (Dialog, "Interface files", ["*.i"]);
      add_Filter (Dialog, "All files",       ["*"]);

      if the_Filename /= ""
      then
         Success := Set_Current_Folder (+Dialog, ada.Directories.containing_Directory (to_String (the_Filename)));
      end if;

      if Action = Action_Save
      then
         Set_Current_Name (+Dialog, (if the_Filename = "" then to_String (suggested_Name)
                                                          else short_Name));
      end if;

      declare
         Accepted : constant Boolean := Dialog.Run = Gtk_Response_Accept;
         Filename : constant String  := (if Accepted then Get_Filename (+Dialog)
                                                     else "");
      begin
         Dialog.Destroy;
         return Filename;
      end;
   end chosen_File;



   function chosen_Folder (Title : in String;   From : in String) return String
   --
   -- The folder which the user picks, starting in the folder From, or "" when the dialog is
   -- cancelled.
   --
   is
      use
           gtk.Dialog,
           gtk.File_Chooser,
           gtk.File_Chooser_Dialog;

      Dialog  : Gtk_File_Chooser_Dialog;
      Success : Boolean;
      pragma Unreferenced (Success);
   begin
      open_Chooser (Dialog, Title, "Choose", Action_Select_Folder);
      Success := Set_Current_Folder (+Dialog, From);     -- Else it shows the files used of late, among which no folder may be chosen.

      declare
         Accepted : constant Boolean := Dialog.Run = Gtk_Response_Accept;
         Folder   : constant String  := (if Accepted then Get_Filename (+Dialog)
                                                     else "");
      begin
         Dialog.Destroy;
         return Folder;
      end;
   end chosen_Folder;



   procedure run_Chooser (Dialog : in     gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;
                          Folder : in out unbounded_String;
                          Chosen :    out Filenames.Vector)
   --
   -- Gives the files which the user picks, or none when the dialog is cancelled. The dialog
   -- starts in the Folder, unless that is empty, and the Folder becomes that of the files.
   --
   is
      use
           gtk.Dialog,
           gtk.Enums.String_SList,
           gtk.File_Chooser,
           gtk.File_Chooser_Dialog;

      prior_Window : constant Gtk_Window := front_Window;

      Success      : Boolean;
      pragma Unreferenced (Success);
   begin
      Chosen.clear;
      Set_Select_Multiple (+Dialog, True);

      if Folder /= ""
      then
         Success := Set_Current_Folder (+Dialog, to_String (Folder));
      end if;

      front_Window := Gtk_Window (Dialog);

      if Dialog.Run = Gtk_Response_Accept
      then
         declare
            Filenames : GSlist := Get_Filenames (+Dialog);
            Each      : GSlist := Filenames;
         begin
            while Each /= Null_List
            loop
               Chosen.append (Get_Data (Each));
               Each := Next (Each);
            end loop;

            gtk.Enums.free_String_List (Filenames);
         end;

         if not Chosen.is_Empty
         then
            Folder := to_unbounded_String (ada.Directories.containing_Directory (Chosen.first_Element));
         end if;
      end if;

      front_Window := prior_Window;
      Dialog.Destroy;
   end run_Chooser;



   procedure show_Modules
   is
      Names : unbounded_String;
   begin
      for Each of the_Modules
      loop
         append (Names, (if Names = "" then "" else ", ") & ada.Directories.simple_Name (to_String (Each.Filename)));
      end loop;

      modules_Label.Set_Text (if Names = "" then "none" else to_String (Names));
   end show_Modules;



   procedure on_add_Modules (Self : access Gtk_Button_Record'Class)
   --
   -- Adds the modules which the user picks to those to be imported, with the options which
   -- are remembered for each.
   --
   is
      pragma Unreferenced (Self);

      Dialog : gtk.File_Chooser_Dialog.Gtk_File_Chooser_Dialog;
      Chosen : Filenames.Vector;
   begin
      open_Chooser (Dialog, "Choose the modules to import", "Import", gtk.File_Chooser.Action_Open);
      add_Filter   (Dialog, "Interface files", ["*.i"]);

      if         module_Folder = ""
        and then the_Filename /= ""
      then
         module_Folder := to_unbounded_String (ada.Directories.containing_Directory (to_String (the_Filename)));
      end if;

      run_Chooser (Dialog, module_Folder, Chosen);

      for Each of Chosen
      loop
         if not (for some Module of the_Modules => Module.Filename = Each)
         then
            the_Modules.append (Module.to_Module (Each, Options => saved_Options.Options (of_File => Each)));
         end if;
      end loop;

      show_Modules;

   exception
      when E : others =>
         show_Modules;     -- As some may have been added.
         show_Error ("Unable to import a module." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_add_Modules;



   procedure on_clear_Modules (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      the_Modules.clear;
      show_Modules;
   end on_clear_Modules;



   package_Response : constant gtk.Dialog.Gtk_Response_Type := 1;
   --
   -- That of the header chooser where a package is chosen in place of headers. Not 'Accept',
   -- which the chooser refuses while no file is chosen.



   procedure choose_Package
   --
   -- That named in the entry of the header chooser, where it names one.
   --
   is
      Name : constant String := ada.Strings.fixed.trim (package_Entry.Get_Text, ada.Strings.Both);
   begin
      if Name /= ""
      then
         chosen_Package := to_unbounded_String (Name);
         header_Dialog.Response (package_Response);
      end if;
   end choose_Package;



   procedure on_package_Activate (Self : access gtk.GEntry.Gtk_Entry_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      choose_Package;
   end on_package_Activate;



   procedure on_draft_Package (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      choose_Package;
   end on_draft_Package;



   procedure on_only_Chosen_toggled (Self : access gtk.Toggle_Button.Gtk_Toggle_Button_Record'Class)
   is
   begin
      saved_Options.only_Chosen_is (Self.Get_Active);     -- For the draft, and the next time.

   exception
      when E : others =>
         show_Error ("The choice could not be remembered: " & ada.Exceptions.exception_Message (E));
   end on_only_Chosen_toggled;



   function chosen_Headers return Filenames.Vector
   --
   -- The headers which the user picks, or none when the dialog is cancelled, or a package is
   -- chosen in place of them, as 'chosen_Package' then tells. Any modules which the user picks
   -- with them are in 'the_Modules'.
   --
   is
      use gtk.File_Chooser_Dialog;

      Dialog        : Gtk_File_Chooser_Dialog;
      Result        : Filenames.Vector;

      Column        : Gtk_Box;
      Row           : Gtk_Box;
      Title         : Gtk_Label;
      add_Button    : Gtk_Button;
      clear_Button  : Gtk_Button;

      package_Row   : Gtk_Box;
      package_Title : Gtk_Label;
      draft_Button  : Gtk_Button;
      only_Check    : gtk.Check_Button.Gtk_Check_Button;
      Completion    : gtk.Entry_Completion.Gtk_Entry_Completion;
      Packages      : gtk.List_Store.Gtk_List_Store;     -- Those of pkg-config, which the entry completes the names of.
      Packaged      : constant Filenames.Vector := pkg_Config.all_Packages;
   begin
      open_Chooser (Dialog, "Choose the headers to bind", "Draft", gtk.File_Chooser.Action_Open);
      add_Filter   (Dialog, "C and C++ headers", ["*.h", "*.hh", "*.hpp", "*.hxx", "*.h++", "*.H"]);
      add_Filter   (Dialog, "All files",         ["*"]);

      Gtk_New (Row, gtk.Enums.Orientation_Horizontal, Spacing => 6);
      Gtk_New (Title, "Import modules:");
      Gtk_New (modules_Label);
      Gtk_New (add_Button,   "Add");
      Gtk_New (clear_Button, "Clear");

      add_Button.Set_Tooltip_Text ("Import the modules of other interface files, whose types the headers use. Headers which they bind are left out.");
      add_Button  .On_Clicked (on_add_Modules  'Access);
      clear_Button.On_Clicked (on_clear_Modules'Access);

      Row.Pack_Start (Title,         Expand => False);
      Row.Pack_Start (modules_Label, Expand => False);
      Row.Pack_Start (add_Button,    Expand => False);
      Row.Pack_Start (clear_Button,  Expand => False);

      gtk.List_Store.Gtk_New (Packages, [glib.GType_String]);

      for Each of Packaged
      loop
         declare
            Place : gtk.Tree_Model.Gtk_Tree_Iter;
         begin
            Packages.Append (Place);
            Packages.Set    (Place, 0, Each);
         end;
      end loop;

      gtk.Entry_Completion.Gtk_New (Completion);
      Completion.Set_Model       (gtk.List_Store."+" (Packages));
      Completion.Set_Text_Column (0);

      Gtk_New (package_Row, gtk.Enums.Orientation_Horizontal, Spacing => 6);
      Gtk_New (package_Title, "Or all the headers of the package:");
      gtk.GEntry.Gtk_New (package_Entry);
      Gtk_New (draft_Button, "Draft it");

      package_Entry.Set_Completion       (Completion);
      package_Entry.Set_Placeholder_Text ("as libxml-2.0");
      package_Entry.Set_Tooltip_Text     (  "Draft from the headers of a package of pkg-config which none of its others includes, of those which its"
                                          & " own libraries serve, rather than from those chosen above.");
      package_Entry.On_Activate (on_package_Activate'Access);
      draft_Button .On_Clicked  (on_draft_Package   'Access);

      package_Row.Pack_Start (package_Title, Expand => False);
      package_Row.Pack_Start (package_Entry, Expand => False);
      package_Row.Pack_Start (draft_Button,  Expand => False);

      gtk.Check_Button.Gtk_New (only_Check, "Bind the functions of the chosen headers alone");
      only_Check.Set_Active       (saved_Options.only_Chosen);     -- Ahead of the handler, which remembers it.
      only_Check.Set_Tooltip_Text (  "Import each other header of the library which they include, as an %import binds its types in full, but not"
                                   & " its functions. Else one which defines a structure or an enumeration with a name is included, so that"
                                   & " the draft binds the functions which go with the library's types too.");
      only_Check.On_Toggled       (on_only_Chosen_toggled'Access);

      Gtk_New (Column, gtk.Enums.Orientation_Vertical, Spacing => 6);
      Column.Pack_Start (Row,         Expand => False);
      Column.Pack_Start (package_Row, Expand => False);
      Column.Pack_Start (only_Check,  Expand => False);
      Column.Show_All;

      gtk.File_Chooser.Set_Extra_Widget (+Dialog, Column);

      the_Modules.clear;
      show_Modules;

      chosen_Package := null_unbounded_String;
      header_Dialog  := Dialog;

      run_Chooser (Dialog, header_Folder, Result);
      return Result;
   end chosen_Headers;



   -------------
   --- Colouring
   --

   procedure set_Colours
   --
   -- Those of the syntax. They are quiet, and lighter where the theme's text is light, as it is
   -- on a dark background. The code of a block is shaded faintly by the colour of the text. The
   -- lines of the source which swig4ada does not see are fainter than its comments.
   --
   is
      use gdk.RGBA;

      use type glib.Gdouble;

      Ink  : Gdk_RGBA;
      Dark : Boolean;


      procedure set_Ink (Tag : in gtk.Text_Tag.Gtk_Text_Tag;   on_Light : in String;   on_Dark : in String)
      is
         the_Colour : Gdk_RGBA;
         Parsed     : Boolean;
      begin
         Parse (the_Colour, (if Dark then on_Dark else on_Light), Parsed);

         if Parsed
         then
            Set_Property (Tag, gtk.Text_Tag.Foreground_Rgba_Property, the_Colour);
         end if;
      end set_Ink;

   begin
      gtk.Style_Context.Get_Style_Context (text_View).Get_Color (gtk.Enums.Gtk_State_Flag_Normal, Ink);
      Dark := 0.299 * Ink.Red + 0.587 * Ink.Green + 0.114 * Ink.Blue > 0.5;     -- How bright the text is, to the eye.

      set_Ink (syntax_Tags (Syntax.Comment),      on_Light => "#6a737d",   on_Dark => "#9aa4ae");
      set_Ink (syntax_Tags (Syntax.Directive),    on_Light => "#0550ae",   on_Dark => "#79b8ff");
      set_Ink (syntax_Tags (Syntax.Preprocessor), on_Light => "#8250df",   on_Dark => "#d2a8ff");
      set_Ink (syntax_Tags (Syntax.Literal),      on_Light => "#116329",   on_Dark => "#7ee787");
      set_Ink (unseen_Tag,                        on_Light => "#a0a8b0",   on_Dark => "#6e7681");     -- Fainter than the comments.

      Set_Property (syntax_Tags (Syntax.Code),
                    gtk.Text_Tag.Paragraph_Background_Rgba_Property,
                    (Ink.Red, Ink.Green, Ink.Blue, Alpha => 0.06));
   end set_Colours;



   procedure apply_Syntax (Buffer : in Gtk_Text_Buffer;
                           of_Ada : in Boolean := False)
   --
   -- Colours the whole of the Buffer's text, the editor's or the source's, by its syntax: that
   -- of Ada where of_Ada, as of a spec which swig4ada wrote, else that of an interface file,
   -- which is near enough that of C. Its brackets are read too, so that those at its cursor
   -- are found at once.
   --
   is
      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      Buffer.Get_Bounds (Start, the_End);

      for Each of syntax_Tags
      loop
         Buffer.Remove_Tag (Each, Start, the_End);
      end loop;

      declare
         use type glib.Gint;

         type Offsets      is array (Positive range <>) of glib.Gint;
         type Offsets_view is access Offsets;

         procedure free is new ada.Unchecked_Deallocation (Offsets, Offsets_view);

         Text      : constant String             := Buffer.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         Spans     : constant Syntax.Span_Vector := (if of_Ada then Syntax.Ada_Spans_of (Text)
                                                               else Syntax.Spans_of     (Text));
         Offset_of :          Offsets_view       := new Offsets (Text'First .. Text'Last + 1);     -- Of the character which each byte begins, and of the end,
         Count     :          glib.Gint          := 0;                                             -- as Gtk counts by character.
         First     :          gtk.Text_Iter.Gtk_Text_Iter;
         Last      :          gtk.Text_Iter.Gtk_Text_Iter;
      begin
         for Each in Text'Range
         loop
            Offset_of (Each) := Count;

            if Character'Pos (Text (Each)) not in 16#80# .. 16#BF#     -- Not a byte which goes on with a character.
            then
               Count := Count + 1;
            end if;
         end loop;

         Offset_of (Offset_of'Last) := Count;

         for Each of Spans
         loop
            Buffer.Get_Iter_At_Offset (First, Offset_of (Each.First));
            Buffer.Get_Iter_At_Offset (Last,  Offset_of (Each.Last + 1));
            Buffer.Apply_Tag          (syntax_Tags (Each.Kind), First, Last);
         end loop;

         declare
            Brackets : Syntax.Bracket_Vector := Syntax.Brackets_of (Text, Spans);


            function to_Characters (the_Bracket : in Syntax.Bracket) return Syntax.Bracket
            is (if the_Bracket.First = 0 then the_Bracket
                                         else (First => Natural (Offset_of (the_Bracket.First)) + 1,     -- Counted from 1.
                                               Last  => Natural (Offset_of (the_Bracket.Last))  + 1));

         begin
            for Each of Brackets
            loop
               Each := (Own   => to_Characters (Each.Own),
                        Match => to_Characters (Each.Match));
            end loop;

            if Buffer = the_Text
            then   Syntax.bracket_Vectors.Move (Target => text_Brackets,   Source => Brackets);
            else   Syntax.bracket_Vectors.Move (Target => source_Brackets, Source => Brackets);
            end if;
         end;

         free (Offset_of);
      end;
   end apply_Syntax;



   ----------------------
   --- The Interface File
   --

   procedure remember_Options
   --
   -- Keeps the options, the libraries and the place of the editor's cursor, for the next time
   -- that the interface file is opened. A failure is but told of among the messages, as it
   -- ought not to stop what the user is doing.
   --
   is
      use type glib.Gint;

      Cursor : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if the_Filename /= ""
      then
         the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);

         saved_Options.Options_are   (options_Entry  .Get_Text, for_File => to_String (the_Filename));
         saved_Options.Libraries_are (libraries_Entry.Get_Text, for_File => to_String (the_Filename));
         saved_Options.Place_is      ((Line   => Natural (gtk.Text_Iter.Get_Line        (Cursor) + 1),
                                       Column => Natural (gtk.Text_Iter.Get_Line_Offset (Cursor) + 1)),
                                      for_File => to_String (the_Filename));
      end if;

   exception
      when E : others =>
         add_Message ("Unable to remember the options: " & ada.Exceptions.exception_Message (E) & ada.Characters.latin_1.LF);
   end remember_Options;



   procedure recall_Options
   is
   begin
      options_Entry  .Set_Text ("");
      libraries_Entry.Set_Text ("");

      if the_Filename /= ""
      then
         options_Entry  .Set_Text (saved_Options.Options   (of_File => to_String (the_Filename)));
         libraries_Entry.Set_Text (saved_Options.Libraries (of_File => to_String (the_Filename)));
      end if;

   exception
      when E : others =>
         add_Message ("Unable to recall the options: " & ada.Exceptions.exception_Message (E) & ada.Characters.latin_1.LF);
   end recall_Options;



   ------------------
   --- The file itself
   --
   -- Another program may change the interface file while it is edited here, as an editor or
   -- 'git checkout' may. It is read again then, as one edit, which undo takes back.
   --

   procedure disk_is (Text : in String)
   --
   -- Notes the Text as that of the interface file, as it was read or written here, or as the
   -- user chose to keep the edits here rather than read it.
   --
   is
      Filename : constant String := to_String (the_Filename);
   begin
      disk_Text := to_unbounded_String (Text);
      disk_Time := ada.Directories.Modification_Time (Filename);
      disk_Size := ada.Directories.Size              (Filename);

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error =>
         null;     -- It is not there, so there is no change to see.
   end disk_is;



   function disk_Changed return Boolean
   --
   -- Whether the interface file has another text than it had when 'disk_is' was told of it.
   -- One which is written again with the same text, as by 'touch', is noted as it is now.
   --
   is
      use type ada.Calendar.Time,
               ada.Directories.File_Size;

      Filename : constant String := to_String (the_Filename);
   begin
      if        Filename = ""
        or else not ada.Directories.Exists (Filename)     -- Saving writes it again.
        or else (    ada.Directories.Modification_Time (Filename) = disk_Time
                 and ada.Directories.Size              (Filename) = disk_Size)
      then
         return False;
      end if;

      declare
         Text : constant String := text_File.load (Filename);
      begin
         if Text = disk_Text
         then
            disk_is (Text);
            return False;
         end if;
      end;

      return True;

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error
         | ada.IO_Exceptions.Device_Error =>
         return False;     -- As when it is removed meanwhile.
   end disk_Changed;



   procedure read_Again (Text : in String)
   --
   -- Makes the text of the editor the Text, which is that of the interface file, by one edit of
   -- the span which differs, so that the cursor keeps its place where that is outside of it,
   -- and one undo takes it back. The text is then as it was saved.
   --
   is
      use type glib.Gint;

      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      the_Text.Get_Bounds (Start, the_End);

      declare
         Change : constant History.Replacement := History.Difference (the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True),
                                                                      Text);
      begin
         if Change.Deleted > 0 or Length (Change.Text) > 0
         then
            the_Text.Get_Iter_At_Offset (Start,   glib.Gint (Change.Offset));
            the_Text.Get_Iter_At_Offset (the_End, glib.Gint (Change.Offset + Change.Deleted));

            the_Text.Begin_User_Action;
            the_Text.Delete (Start, the_End);
            the_Text.Insert (Start, to_String (Change.Text));
            the_Text.End_User_Action;
         end if;
      end;

      the_History.mark_Saved;
      the_Text.Set_Modified (False);
      disk_is (Text);

      show_History;
      show_Title;
   end read_Again;



   procedure check_Disk (Asking : in Boolean)
   --
   -- Reads the interface file again where another program changed it: at once where it has no
   -- edits here which are not saved, else where the user agrees, but for a text which is not
   -- UTF-8. Unless Asking, as while the user is in another window, that is left until later.
   --
   is
   begin
      if        checking_Disk
        or else not disk_Changed
      then
         return;
      end if;

      checking_Disk := True;

      declare
         Text : constant String := text_File.load (to_String (the_Filename));
      begin
         if not is_UTF_8 (Text)
         then
            disk_is (Text);
            show_Status ("'" & short_Name & "' was changed by another program, to what is not UTF-8 text, so it is not read again.");

         elsif not the_Text.Get_Modified
         then
            read_Again (Text);
            show_Status ("Read '" & short_Name & "' again, as another program changed it. Undo brings back what was here.");

         elsif Asking
         then
            if agreed ("'" & short_Name & "' was changed by another program, and has edits here which are not saved. "
                       & "Read it again? Undo then brings the edits back.")
            then
               read_Again (Text);
               show_Status ("Read '" & short_Name & "' again, as another program changed it. Undo brings back the edits.");
            else
               disk_is (Text);     -- So as not to ask again, unless it changes again.
               show_Status ("Kept the edits here. Saving '" & short_Name & "' writes over what the other program changed.");
            end if;
         end if;
      end;

      checking_Disk := False;

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error
         | ada.IO_Exceptions.Device_Error =>
         checking_Disk := False;     -- As when it is removed meanwhile.
   end check_Disk;



   procedure check_Source;
   --
   -- Shows the file of the source again where it has changed on disk since it was read, as a
   -- run rewrites the specs and the wrapper; but not while swig4ada, a pretty printer or a
   -- compiler runs, as a file may be half written. Ahead of its body, which needs show_Source.



   function on_disk_Tick return Boolean
   --
   -- Each second, as there is no Gtk binding of a file monitor here, but not while a dialog
   -- or a menu holds the input, as when saving asks whether to write over the change: the
   -- window may still be active under it, as where there is no window manager. True is
   -- returned, so as to be called again.
   --
   is
   begin
      if gtk.Main.Grab_Get_Current = null
      then
         check_Disk (Asking => the_Window.Is_Active);
         check_Source;
      end if;

      return True;

   exception
      when E : others =>
         checking_Disk := False;
         show_Error (ada.Exceptions.exception_Message (E));
         return True;
   end on_disk_Tick;



   procedure Document_is (Filename : in String;   Text : in String)
   is
      use gtk.Text_Iter;

      Start : Gtk_Text_Iter;
   begin
      remember_Options;     -- Of the file being left.
      the_Filename   := to_unbounded_String (Filename);
      suggested_Name := to_unbounded_String ("untitled.i");
      recall_Options;

      Recording := False;
      the_Text.Set_Text (Text);
      Recording := True;

      the_History.clear;
      the_Text.Set_Modified   (False);
      the_Text.Get_Start_Iter (Start);
      the_Text.Place_Cursor   (Start);

      show_History;
      show_Title;     -- As the name may change where the modified mark does not.
   end Document_is;



   procedure load (Filename : in String);
   --
   -- Opens the interface file of the Filename in the editor.



   procedure on_open_Recent (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Of an item of the recent files: opens its file, where the edits may be left.
   --
   is
   begin
      if may_discard_Edits
      then
         load (to_String (source_Item (Self).Filename));
      end if;
   end on_open_Recent;



   procedure fill_Recent
   --
   -- Makes the menu of the recent files anew (saved_Options.recent_Files), but for that of the
   -- editor, each by its full name, from '~' where it is within the home folder. That of a file
   -- which is no longer there is greyed out.
   --
   is
      use gtk.Menu;

      Home     : constant String   := ada.environment_Variables.Value ("HOME", Default => "");
      the_Menu : constant Gtk_Menu := Gtk_Menu_New;
      Count    :          Natural  := 0;
   begin
      for Each of saved_Options.recent_Files
      loop
         if Each /= the_Filename
         then
            declare
               the_Item : constant source_Item := new source_Item_Record;
            begin
               gtk.Menu_Item.Initialize_With_Label (the_Item, Filenames.from_Home (Each, Home));
               the_Item.Filename := to_unbounded_String (Each);

               if ada.Directories.exists (Each)
               then
                  the_Item.Set_Tooltip_Text ("Open " & Each);
                  the_Item.On_Activate      (on_open_Recent'Access);
               else
                  the_Item.Set_Tooltip_Text (Each & " is no longer there");
                  the_Item.Set_Sensitive    (False);
               end if;

               the_Menu.Append (the_Item);
               Count := Count + 1;
            end;
         end if;
      end loop;

      if Count = 0
      then
         declare
            the_Item : constant gtk.Menu_Item.Gtk_Menu_Item := gtk.Menu_Item.Gtk_Menu_Item_New_With_Label ("No other interface file has been opened here");
         begin
            the_Item.Set_Sensitive (False);
            the_Menu.Append (the_Item);
         end;
      end if;

      the_Menu.Show_All;
      recent_Button.Set_Popup (the_Menu);

   exception
      when E : others =>
         show_Status ("Unable to read the recent files: " & ada.Exceptions.exception_Message (E));
   end fill_Recent;



   procedure remember_Recent (Filename : in String)
   --
   -- Puts the file first among the recent files, for this session and the next.
   --
   is
   begin
      saved_Options.add_Recent (Filename);
      fill_Recent;

   exception
      when E : others =>
         show_Status ("Unable to remember the recent files: " & ada.Exceptions.exception_Message (E));
   end remember_Recent;



   function scroll_to_Goal return Boolean
   --
   -- Scrolls the editor to the line which put_Cursor put its cursor on, once Gtk has laid out
   -- the text: until then it does not know its height, and the scroll stops near the top.
   -- False is returned, so as to be called but once.
   --
   is
   begin
      text_View.Scroll_To_Mark (the_Text.Get_Mark ("go to line"), Within_Margin => 0.0,
                                                                  Use_Align     => True,
                                                                  Xalign        => 0.0,
                                                                  Yalign        => 0.3);
      return False;
   end scroll_to_Goal;



   procedure recall_Place
   --
   -- Puts the editor's cursor where it was when the interface file was last left.
   --
   is
      Goal   : constant Search.Position := saved_Options.Place (of_File => to_String (the_Filename));
      Scroll :          glib.Main.G_Source_Id;
      pragma Unreferenced (Scroll);
   begin
      if Goal.Line /= 0
      then
         put_Cursor (text_View, Goal);
         Scroll := glib.Main.Idle_Add (scroll_to_Goal'Access);     -- Left until idle, as Gtk has yet to lay the text out.
      end if;

   exception
      when E : others =>
         add_Message ("Unable to recall the place of the cursor: " & ada.Exceptions.exception_Message (E) & ada.Characters.latin_1.LF);
   end recall_Place;



   procedure load (Filename : in String)
   is
   begin
      declare
         Name : constant String := Filenames.absolute (Filename);
         Text : constant String := text_File.load (Name);
      begin
         if is_UTF_8 (Text)
         then
            Document_is     (Name, Text);
            disk_is         (Text);
            remember_Recent (Name);
            recall_Place;
            show_Status     ("Opened '" & Name & "'.");
         else
            show_Error ("'" & Name & "' is not UTF-8 text, which is all that can be edited.");
         end if;
      end;

   exception
      when E : others =>
         show_Error ("Unable to open '" & Filename & "'." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end load;



   procedure show_Draft (the_Draft : in Draft.Item;   Source : in String)
   --
   -- Puts the Draft in the editor, as an edit, with its options and libraries. It is of the
   -- Source, as "'png.h'", which the status tells.
   --
   is
      use gtk.Text_Iter;

      Start : Gtk_Text_Iter;
   begin
      if not is_UTF_8 (to_String (the_Draft.Text))
      then
         show_Error ("The name of a header is not UTF-8 text, which is all that can be edited.");
         return;
      end if;

      Document_is (Filename => "", Text => "");

      the_Text.Insert_At_Cursor (to_String (the_Draft.Text));     -- As an edit, so that it is yet to be saved.
      the_Text.Get_Start_Iter   (Start);
      the_Text.Place_Cursor     (Start);

      suggested_Name := the_Draft.Name & ".i";
      options_Entry  .Set_Text (to_String (the_Draft.Options));
      libraries_Entry.Set_Text (to_String (the_Draft.Libraries));     -- So that Compile links with them.
      reveal_Cursor;

      show_Status (  "Drafted an interface file from " & Source
                   & (if the_Draft.Libraries = "" then ""
                                                  else ", to be linked with " & to_String (the_Draft.Libraries))
                   & ". Look it over, then generate.");
   end show_Draft;



   function Image (Headers : in Filenames.Vector) return String
   --
   -- As "'png.h'", or "3 headers".
   --
   is (if Natural (Headers.Length) = 1
       then   "'" & ada.Directories.simple_Name (Headers.first_Element) & "'"
       else   ada.Strings.fixed.trim (Headers.Length'Image, ada.Strings.Left) & " headers");



   procedure draft_from (Headers : in Filenames.Vector)
   --
   -- Imports 'the_Modules'.
   --
   is
   begin
      show_Draft (Draft.to_Draft (Headers, the_Modules, only_Chosen => saved_Options.only_Chosen),
                  Source => Image (Headers));
   end draft_from;



   procedure draft_Package (Package_Name : in String)
   --
   -- Of its headers (Draft.package_Headers). Imports 'the_Modules'.
   --
   is
      Headers : constant Filenames.Vector := Draft.package_Headers (Package_Name);
   begin
      show_Draft (Draft.package_Draft (Package_Name, Headers, the_Modules, only_Chosen => saved_Options.only_Chosen),
                  Source => Image (Headers) & " of the package '" & Package_Name & "'");
   end draft_Package;



   procedure save (Filename : in String;   Saved : out Boolean)
   is
      use gtk.Text_Iter;

      Start, the_End : Gtk_Text_Iter;
   begin
      Saved := False;

      if         Filename = the_Filename
        and then disk_Changed
        and then not agreed ("'" & short_Name & "' was changed by another program since it was read here. Save over its changes?")
      then
         show_Status ("Not saved, so as to keep what the other program changed.");
         return;
      end if;

      the_Text.Get_Bounds (Start, the_End);

      declare
         Text : constant String := the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
      begin
         text_File.save (Filename, Text);

         the_Filename := to_unbounded_String (Filename);
         Saved        := True;

         disk_is (Text);
      end;

      the_History.mark_Saved;
      the_Text.Set_Modified (False);
      show_Title;
      remember_Recent (Filename);
      show_Status ("Saved '" & Filename & "'.");

   exception
      when E : others =>
         show_Error ("Unable to save '" & Filename & "'." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end save;



   procedure save_as (Saved : out Boolean)
   is
      Filename : constant String := chosen_File ("Save the interface file", "Save", gtk.File_Chooser.Action_Save);
   begin
      if Filename = ""
      then   Saved := False;
      else   save (Filename, Saved);
      end if;
   end save_as;



   procedure save (Saved : out Boolean)
   is
   begin
      if the_Filename = ""
      then   save_as (Saved);
      else   save (to_String (the_Filename), Saved);
      end if;
   end save;



   ----------
   --- Fixing
   --

   function whole_Text (Buffer : in Gtk_Text_Buffer) return String
   is
      Start, the_End : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      Buffer.Get_Bounds (Start, the_End);
      return Buffer.Get_Text (Start, the_End, Include_Hidden_Chars => True);     -- With the messages which "Warnings only" hides, so that their lines are counted.
   end whole_Text;



   function swig_Library_Folder return String
   --
   -- Where swig4ada has its library. It is asked but once.
   --
   is
   begin
      if not library_Asked
      then
         swig_Library  := to_unbounded_String (Generator.library_Folder);
         library_Asked := True;
      end if;

      return to_String (swig_Library);
   end swig_Library_Folder;



   function run_Context return Fix.Context
   --
   -- That of the latest run, made once.
   --
   is
   begin
      if not has_Context
      then
         the_Context := Fix.to_Context (Filename => to_String (run_Filename),
                                        Options  => to_String (run_Options),
                                        Messages => whole_Text (the_Messages),
                                        Library  => swig_Library_Folder,
                                        Linked   => to_String (run_Libraries));
         has_Context := True;
      end if;

      return the_Context;
   end run_Context;



   function Fixes_for (Message : in String) return Fix.Vector
   --
   -- There are none while the messages are yet to come, nor for those about a file which is no
   -- longer the one being edited.
   --
   is
   begin
      if        the_Generator.is_Running
        or else the_Filename  = ""
        or else the_Filename /= run_Filename
      then
         return [];
      end if;

      return Fix.Fixes_for (Message, Within => run_Context,
                                     Text   => whole_Text (the_Text));
   end Fixes_for;



   procedure apply (the_Fix : in Fix.Item)
   --
   -- Puts the cursor at the first line which is added, where any is.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Site   : Gtk_Text_Iter;
      Offset : glib.Gint := 0;
   begin
      if the_Fix.Standard /= ""
      then
         options_Entry.Set_Text (Module.with_Standard (options_Entry.Get_Text, to_String (the_Fix.Standard)));
      end if;

      if the_Fix.Platform
      then
         options_Entry.Set_Text (Module.with_Platform (options_Entry.Get_Text));
      end if;

      if the_Fix.Folder /= ""
      then
         options_Entry.Set_Text (Module.with_Folder (options_Entry.Get_Text, to_String (the_Fix.Folder)));
      end if;

      for Each of the_Fix.Defined
      loop
         options_Entry.Set_Text (Module.with_Definition (options_Entry.Get_Text, Each));
      end loop;

      if not the_Fix.Linked.is_Empty
      then
         libraries_Entry.Set_Text (Fix.with_Linked (libraries_Entry.Get_Text, the_Fix));
      end if;

      for Each of the_Fix.Removed     -- Bodies which an earlier run of swig4ada left, which undo can not put back.
      loop
         if ada.Directories.exists (Each)
         then
            ada.Directories.delete_File (Each);
         end if;
      end loop;

      if the_Fix.Pieces.is_Empty
      then
         declare
            Given   : Filenames.Vector;     -- The options which it gives.
            Removed : Filenames.Vector;     -- The simple names of the files which it removes.


            function Told (Words : in Filenames.Vector) return String
            is
               Result : unbounded_String;
            begin
               for Each in 1 .. Words.last_Index
               loop
                  append (Result, (if    Each = 1               then ""
                                   elsif Each = Words.last_Index then " and "
                                   else                               ", ")
                                  & Words (Each));
               end loop;

               return to_String (Result);
            end Told;

         begin
            if the_Fix.Standard /= "" then   Given.append (to_String (the_Fix.Standard));             end if;
            if the_Fix.Platform       then   Given.append ("-platform-macros");                       end if;
            if the_Fix.Folder   /= "" then   Given.append ("-I" & to_String (the_Fix.Folder));        end if;
            Given.append_Vector (the_Fix.Defined);

            for Each of the_Fix.Removed
            loop
               Removed.append (ada.Directories.simple_Name (Each));
            end loop;

            declare
               Removal : constant String := (if Removed.is_Empty then ""
                                             else "Removed " & Told (Removed) & ", which an earlier run of swig4ada wrote. ");
            begin
               if Given.is_Empty and the_Fix.Linked.is_Empty
               then
                  show_Status (Removal & "Compile again to see what it does.");

               elsif Given.is_Empty
               then
                  show_Status (Removal & "The libraries now have " & Told (the_Fix.Linked) & ". Compile again to see what it does.");

               elsif the_Fix.Linked.is_Empty
               then
                  show_Status (Removal & "The options now have " & Told (Given) & ". Generate again to see what it does.");
               else
                  show_Status (  Removal & "The options now have " & Told (Given) & ", and the libraries " & Told (the_Fix.Linked)
                               & ". Compile again to see what it does.");
               end if;
            end;
         end;

         return;
      end if;

      the_Text.begin_User_Action;     -- So that all of it is undone at once.

      for Each of the_Fix.Pieces
      loop
         declare
            Added : constant String := to_UTF_8 (to_String (Each.Text));
         begin
            the_Text.Get_Iter_At_Line (Site, glib.Gint (Each.Line) - 1);     -- The end, when there are fewer lines.
            Offset := Get_Offset (Site);
            the_Text.Insert (Site, Added);

            if Added (Added'First) = ada.Characters.latin_1.LF
            then
               Offset := Offset + 1;
            end if;
         end;
      end loop;

      the_Text.end_User_Action;

      the_Text.Get_Iter_At_Offset (Site, Offset);
      the_Text.Place_Cursor       (Site);

      reveal_Cursor;
      show_Status ("Added to the interface file. Generate again to see what it does.");
   end apply;



   -------------
   --- Searching
   --
   -- The find bar searches whichever of the text, the source and the messages had the focus
   -- last.
   --

   function searched_Text return Gtk_Text_Buffer
   is (case Searched
       is
          when in_Text     => the_Text,
          when in_Source   => the_Source,
          when in_Messages => the_Messages);


   function searched_View return Gtk_Text_View
   is (case Searched
       is
          when in_Text     => text_View,
          when in_Source   => source_View,
          when in_Messages => messages_View);


   function found_Tag return gtk.Text_Tag.Gtk_Text_Tag
   is (if Searched = in_Messages then message_Found else text_Found);


   function current_Tag return gtk.Text_Tag.Gtk_Text_Tag
   is (if Searched = in_Messages then message_Current else text_Current);



   procedure selection_Bounds (First : out Natural;   Last : out Natural)
   --
   -- The offsets of the selection, both those of the cursor when there is none.
   --
   is
      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      searched_Text.Get_Selection_Bounds (Start, the_End, Ignored);

      First := Natural (gtk.Text_Iter.Get_Offset (Start));
      Last  := Natural (gtk.Text_Iter.Get_Offset (the_End));
   end selection_Bounds;



   procedure place_at_Selection
   --
   -- Takes the selection for where the search goes on from. The selection itself is not read
   -- when a match is sought, as Gtk drops it to the cursor when another widget, such as the
   -- find entry as it takes the focus, selects text.
   --
   is
   begin
      selection_Bounds (found_First, found_Last);
   end place_at_Selection;



   procedure show_Found
   --
   -- Which of the matches the search is at, by its mark and in the find bar, and how many
   -- there are, or that there are none.
   --
   is
      use
           ada.Strings,
           ada.Strings.fixed;

      Style   : constant gtk.Style_Context.Gtk_Style_Context := gtk.Style_Context.Get_Style_Context (find_Entry);
      Count   : constant Natural                             := Natural (the_Matches.Length);
      Current : constant Natural                             := Search.index_of (the_Matches, Offset => found_First,
                                                                                              Length => found_Last - found_First);
      Start   :          gtk.Text_Iter.Gtk_Text_Iter;
      the_End :          gtk.Text_Iter.Gtk_Text_Iter;
   begin
      searched_Text.Get_Bounds (Start, the_End);
      searched_Text.Remove_Tag (current_Tag, Start, the_End);

      if Current /= 0
      then
         searched_Text.Get_Iter_At_Offset (Start,   glib.Gint (found_First));
         searched_Text.Get_Iter_At_Offset (the_End, glib.Gint (found_Last));
         searched_Text.Apply_Tag          (current_Tag, Start, the_End);
      end if;

      Style.Remove_Class ("error");

      if find_Entry.Get_Text = ""
      then
         found_Label.Set_Text ("");

      elsif Count = 0
      then
         found_Label.Set_Text ("Not found");
         Style.Add_Class      ("error");     -- Which the theme shows in red.

      elsif Current = 0
      then
         found_Label.Set_Text (trim (Count'Image, Left) & (if Count = 1 then " match" else " matches"));

      else
         found_Label.Set_Text (trim (Current'Image, Left) & " of " & trim (Count'Image, Left) & to_String (wrap_Note));
      end if;
   end show_Found;



   procedure mark_Visible
   --
   -- Marks the matches which are in view, and those of the lines around it, unless they are
   -- marked already. To mark every match would take 2 s for the 865,000 of 'e' in simdjson.h,
   -- and to take the marks away again 0.3 s.
   --
   is
      use type glib.Gint;

      Margin  : constant glib.Gint := 100;     -- Lines above and below, so that a short scroll shows them marked already.

      Visible :          gdk.Rectangle.Gdk_Rectangle;
      Top     : aliased  gtk.Text_Iter.Gtk_Text_Iter;
      Bottom  : aliased  gtk.Text_Iter.Gtk_Text_Iter;
      Start   :          gtk.Text_Iter.Gtk_Text_Iter;
      the_End :          gtk.Text_Iter.Gtk_Text_Iter;
      First   :          Natural;
      Last    :          Natural;
      Ignored :          Boolean;
   begin
      searched_View.Get_Visible_Rect (Visible);

      Ignored := searched_View.Get_Iter_At_Location (Top'Access,    Visible.X, Visible.Y);
      Ignored := searched_View.Get_Iter_At_Location (Bottom'Access, Visible.X, Visible.Y + Visible.Height);

      gtk.Text_Iter.Backward_Lines (Top,    Margin,     Ignored);     -- To the start of a line,
      gtk.Text_Iter.Forward_Lines  (Bottom, Margin + 1, Ignored);     -- and to that of the line after, or to the end.

      First := Natural (gtk.Text_Iter.Get_Offset (Top));
      Last  := Natural (gtk.Text_Iter.Get_Offset (Bottom));

      if First >= marked_First and then Last <= marked_Last
      then
         return;
      end if;

      for Each in Search.first_at (the_Matches, From => First) .. the_Matches.last_Index
      loop
         exit when the_Matches (Each).Offset >= Last;

         searched_Text.Get_Iter_At_Offset (Start,   glib.Gint (the_Matches (Each).Offset));
         searched_Text.Get_Iter_At_Offset (the_End, glib.Gint (the_Matches (Each).Offset + the_Matches (Each).Length));
         searched_Text.Apply_Tag          (found_Tag, Start, the_End);
      end loop;

      marked_First := First;
      marked_Last  := Last;
   end mark_Visible;



   procedure find_Matches
   --
   -- Of what is searched, while the find bar is shown, and those in view marked. Else the marks
   -- are taken away.
   --
   is
      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      searched_Text.Get_Bounds (Start, the_End);
      searched_Text.Remove_Tag (found_Tag,   Start, the_End);
      searched_Text.Remove_Tag (current_Tag, Start, the_End);
      the_Matches.clear;

      marked_First := 0;     -- None.
      marked_Last  := 0;

      if not find_Bar.Get_Visible
      then
         return;
      end if;

      the_Matches := Search.Matches_in (searched_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True),
                                        find_Entry.Get_Text,
                                        match_Case  => case_Check .Get_Active,
                                        whole_Words => words_Check.Get_Active);

      if         Searched = in_Messages
        and then glib.Properties.Get_Property (progress_Tag, gtk.Text_Tag.Invisible_Property)     -- 'Warnings only' hides the lines of progress,
      then
         declare
            Shown : Search.Match_Vector;
            Site  : gtk.Text_Iter.Gtk_Text_Iter;
         begin
            for Each of the_Matches
            loop
               the_Messages.Get_Iter_At_Offset (Site, glib.Gint (Each.Offset));

               if not gtk.Text_Iter.Has_Tag (Site, progress_Tag)     -- so their matches are passed over.
               then
                  Shown.append (Each);
               end if;
            end loop;

            the_Matches := Shown;
         end;
      end if;

      mark_Visible;
      show_Found;
   end find_Matches;



   procedure select_Match (Index : in Positive)
   --
   -- Puts the search at it, and the cursor, and scrolls to it. The focus is left
   -- where it is, as in the find bar.
   --
   -- The match is marked, not selected, while the bar is shown: to select it would take the
   -- primary selection from the find entry, which would then drop its own, so that typing
   -- there would add to what is sought rather than replace it. It is selected as the bar is
   -- closed.
   --
   is
      the_Match : constant Search.Match := the_Matches (Index);
      First     :          gtk.Text_Iter.Gtk_Text_Iter;
   begin
      searched_Text.Get_Iter_At_Offset (First, glib.Gint (the_Match.Offset));
      searched_Text.Place_Cursor       (First);

      found_First := the_Match.Offset;
      found_Last  := the_Match.Offset + the_Match.Length;

      searched_View.Scroll_To_Mark (searched_Text.Get_Insert, Within_Margin => 0.1,
                                                              Use_Align     => False,
                                                              Xalign        => 0.0,
                                                              Yalign        => 0.0);
      show_Found;
   end select_Match;



   procedure find_Next (Forward : in Boolean)
   --
   -- Selects the match after the selection, or the one before it, going round from the end of
   -- the text to its start, or the other way. The find bar is shown, if it was not.
   --
   is
      First : Natural;
      Last  : Natural;
      Index : Natural;
   begin
      if not find_Bar.Get_Visible
      then
         find_Bar.Show;
      end if;

      if find_Entry.Get_Text = ""
      then
         find_Entry.Grab_Focus;
         return;
      end if;

      find_Matches;     -- Afresh, as the search may not yet have caught up with what is typed.

      First := found_First;
      Last  := found_Last;

      if Forward
      then
         Index := Search.following (the_Matches, From => Last);
      else
         Index := Search.preceding (the_Matches, Before => First);
      end if;

      if Index = 0
      then
         return;     -- 'Not found' is shown.
      end if;

      wrap_Note := null_unbounded_String;

      if    Forward     and then the_Matches (Index).Offset < Last
      then
         wrap_Note := to_unbounded_String (" (wrapped)");

      elsif not Forward and then the_Matches (Index).Offset >= First
      then
         wrap_Note := to_unbounded_String (" (wrapped)");
      end if;

      select_Match (Index);
   end find_Next;



   procedure find_as_Typed
   --
   -- Selects the first match from the start of the place, so that the match grows as more of
   -- what is sought is typed.
   --
   is
      First : constant Natural := found_First;
      Index :          Natural;
   begin
      wrap_Note := null_unbounded_String;
      find_Matches;

      Index := Search.following (the_Matches, From => First);

      if Index /= 0
      then
         if the_Matches (Index).Offset < First
         then
            wrap_Note := to_unbounded_String (" (wrapped)");
         end if;

         select_Match (Index);
      end if;
   end find_as_Typed;



   procedure search_in (What : in Searchable)
   --
   -- Makes the find bar search the text, the source or the messages, from the cursor or what is
   -- selected there. The marks of that which it searched are taken away.
   --
   is
      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if What = Searched
      then
         return;
      end if;

      searched_Text.Get_Bounds (Start, the_End);
      searched_Text.Remove_Tag (found_Tag,   Start, the_End);
      searched_Text.Remove_Tag (current_Tag, Start, the_End);

      Searched  := What;
      wrap_Note := null_unbounded_String;

      replace_Entry .Set_Sensitive (What = in_Text);
      replace_Button.Set_Sensitive (What = in_Text);
      all_Button    .Set_Sensitive (What = in_Text);
      find_Entry.Set_Placeholder_Text (case What
                                       is
                                          when in_Text     => "Find",
                                          when in_Source   => "Find in the source",
                                          when in_Messages => "Find in the messages");

      place_at_Selection;
      find_Matches;     -- Which marks them, while the bar is shown.
   end search_in;



   procedure open_Find
   --
   -- Shows the find bar, and seeks what is selected, when that is but a part of a line. Where
   -- the bar is shown already, and the user is not in what it searches, the search stays where
   -- it is.
   --
   is
      First : Natural;
      Last  : Natural;
   begin
      if find_Bar.Get_Visible and then not searched_View.Has_Focus
      then
         find_Entry.Grab_Focus;
         return;
      end if;

      place_at_Selection;     -- Before the find entry takes the focus.

      First := found_First;
      Last  := found_Last;

      if Last > First and then Last - First <= 200
      then
         declare
            use type glib.Gint;

            Start    : gtk.Text_Iter.Gtk_Text_Iter;
            the_End  : gtk.Text_Iter.Gtk_Text_Iter;
         begin
            searched_Text.Get_Iter_At_Offset (Start,   glib.Gint (First));
            searched_Text.Get_Iter_At_Offset (the_End, glib.Gint (Last));

            declare
               Selected : constant String := searched_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
            begin
               if ada.Strings.fixed.Index (Selected, [1 => ada.Characters.latin_1.LF]) = 0
               then
                  find_Entry.Set_Text (Selected);
               end if;
            end;
         end;
      end if;

      find_Bar  .Show;
      find_Entry.Grab_Focus;     -- Which selects what it has, so that typing replaces it.
      find_Matches;
   end open_Find;



   procedure close_Find
   --
   -- Selects the match which the search is at, if it is at one.
   --
   is
      use type glib.Gint;

      Current : constant Natural := Search.index_of (the_Matches, Offset => found_First,
                                                                  Length => found_Last - found_First);
      First   :          gtk.Text_Iter.Gtk_Text_Iter;
      Last    :          gtk.Text_Iter.Gtk_Text_Iter;
   begin
      find_Bar.Hide;
      find_Matches;     -- Which takes the marks away.
      searched_View.Grab_Focus;

      if Current /= 0
      then
         searched_Text.Get_Iter_At_Offset (First, glib.Gint (found_First));
         searched_Text.Get_Iter_At_Offset (Last,  glib.Gint (found_Last));
         searched_Text.Select_Range       (Ins => First, Bound => Last);
      end if;
   end close_Find;



   procedure replace_Selection
   --
   -- With what is to replace a match, when the place is one, and then selects the next.
   --
   is
      use type glib.Gint;

      First   : constant Natural := found_First;
      Last    : constant Natural := found_Last;
      Start   :          gtk.Text_Iter.Gtk_Text_Iter;
      the_End :          gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if Searched /= in_Text
      then
         return;
      end if;

      find_Matches;

      if Search.index_of (the_Matches, Offset => First,
                                       Length => Last - First) /= 0
      then
         the_Text.Get_Iter_At_Offset (Start,   glib.Gint (First));
         the_Text.Get_Iter_At_Offset (the_End, glib.Gint (Last));

         the_Text.Begin_User_Action;
         the_Text.Delete (Start, the_End);
         the_Text.Insert (Start, replace_Entry.Get_Text);     -- The cursor, and so the place, is left after it.
         the_Text.End_User_Action;
      end if;

      find_Next (Forward => True);
   end replace_Selection;



   procedure replace_All
   --
   -- As one edit, so that one undo puts every match back.
   --
   is
      use type glib.Gint;

      By      : constant String := replace_Entry.Get_Text;
      Count   :          Natural;
      Start   :          gtk.Text_Iter.Gtk_Text_Iter;
      the_End :          gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if Searched /= in_Text
      then
         return;
      end if;

      find_Matches;
      Count := Natural (the_Matches.Length);

      if Count = 0
      then
         return;
      end if;

      the_Text.Begin_User_Action;

      for Each of reverse the_Matches     -- From the last, so that the offsets of the others still hold.
      loop
         the_Text.Get_Iter_At_Offset (Start,   glib.Gint (Each.Offset));
         the_Text.Get_Iter_At_Offset (the_End, glib.Gint (Each.Offset + Each.Length));
         the_Text.Delete (Start, the_End);
         the_Text.Insert (Start, By);
      end loop;

      the_Text.End_User_Action;

      find_Matches;
      show_Status ("Replaced" & Count'Image & (if Count = 1 then " match." else " matches."));
   end replace_All;



   procedure brackets_Soon;
   --
   -- Marks the brackets at the cursors, before Gtk next draws.



   function colour_Text (Unused : in Boolean) return Boolean
   --
   -- Colours the whole of the text by its syntax, and marks the matches of the find bar again,
   -- where it searches the text.
   -- False is returned, so as to be called but once.
   --
   is
   begin
      colour_Pending := False;
      apply_Syntax (the_Text);
      brackets_Soon;     -- Now that they are read anew.

      if find_Bar.Get_Visible and then Searched = in_Text
      then
         find_Matches;     -- As they may have moved, or be gone.
      end if;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to colour the text: " & ada.Exceptions.exception_Message (E));
         return False;
   end colour_Text;



   package Idle_Sources is new glib.Main.Generic_Sources (Boolean);



   procedure colour_Soon
   --
   -- Before Gtk next draws the text, so that no change is seen uncoloured, and once for all the
   -- changes made meanwhile, as by an undo.
   --
   is
      Colouring : glib.Main.G_Source_Id;
      pragma Unreferenced (Colouring);
   begin
      if not colour_Pending
      then
         colour_Pending := True;
         Colouring      := Idle_Sources.Idle_Add (colour_Text'Access,
                                                  Data     => True,
                                                  Priority => glib.Main.Priority_High_Idle);     -- Gtk draws at a lower priority.
      end if;
   end colour_Soon;



   function find_Again (Unused : in Boolean) return Boolean
   --
   -- The matches in the messages, which have changed, where the find bar searches them, once
   -- a run has ended. A run adds to them at each tick, and to search them afresh each time would
   -- be slow, for the 8,767 lines of podofo; the matches already found stay where they are.
   -- False is returned, so as to be called but once.
   --
   is
   begin
      find_Pending := False;

      if         find_Bar.Get_Visible
        and then Searched = in_Messages
        and then not the_Generator.is_Running
      then
         find_Matches;
      end if;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to search the messages: " & ada.Exceptions.exception_Message (E));
         return False;
   end find_Again;



   procedure find_Soon
   --
   -- Once idle, and once for all the messages which have come meanwhile.
   --
   is
      Finding : glib.Main.G_Source_Id;
      pragma Unreferenced (Finding);
   begin
      if         not find_Pending
        and then find_Bar.Get_Visible
        and then Searched = in_Messages
      then
         find_Pending := True;
         Finding      := Idle_Sources.Idle_Add (find_Again'Access,
                                                Data     => True,
                                                Priority => glib.Main.Priority_Default_Idle);
      end if;
   end find_Soon;



   function mark_Found (Unused : in Boolean) return Boolean
   --
   -- The matches in view of the messages, where the find bar searches them. Gtk is not to be
   -- asked where their lines are while it lays them out, as after 'Warnings only' hides some,
   -- or it fails ('Byte index off the end of the line'). False is returned, so as to be called
   -- but once.
   --
   is
   begin
      found_Pending := False;

      if         find_Bar.Get_Visible
        and then Searched = in_Messages
      then
         mark_Visible;
      end if;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to mark the matches: " & ada.Exceptions.exception_Message (E));
         return False;
   end mark_Found;



   procedure mark_found_Soon
   --
   -- Once Gtk is idle, so has laid out the messages, which it does at a higher priority.
   --
   is
      Marking : glib.Main.G_Source_Id;
      pragma Unreferenced (Marking);
   begin
      if not found_Pending
      then
         found_Pending := True;
         Marking       := Idle_Sources.Idle_Add (mark_Found'Access,
                                                 Data     => True,
                                                 Priority => glib.Main.Priority_Default_Idle);
      end if;
   end mark_found_Soon;



   -----------
   --- Sources
   --

   function is_Edited (Filename : in String) return Boolean
   --
   -- Whether the file, by its absolute name, is the interface file being edited.
   --
   is
      use ada.Directories;
   begin
      return          the_Filename /= ""
             and then full_Name (Filename) = full_Name (to_String (the_Filename));
   end is_Edited;



   function place_File (the_Place : in Message.Place) return String
   --
   -- The absolute name of the file which the place is in.
   --
   is
   begin
      return Filenames.absolute (to_String (the_Place.Filename), to_String (run_Folder));
   end place_File;



   function scroll_Source return Boolean
   --
   -- To the line of its cursor, with the lines before it, which tell of it, and from the start of
   -- the line, rather than from the cursor, which may be at a name within it. False is returned,
   -- so as to be called but once.
   --
   is
      Site : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      the_Source.Get_Iter_At_Mark (Site, the_Source.Get_Insert);
      gtk.Text_Iter.Set_Line_Offset (Site, 0);
      the_Source.Move_Mark (line_Start, Site);

      source_View.Scroll_To_Mark (line_Start, Within_Margin => 0.0,
                                              Use_Align     => True,
                                              Xalign        => 0.0,
                                              Yalign        => 0.3);
      return False;
   end scroll_Source;



   function is_Ada_File (Filename : in String) return Boolean
   is (ada.Directories.Extension (Filename) in "ads" | "adb" | "ada" | "gpr");



   procedure mark_source_Line (Line : in Natural)
   --
   -- Marks the Line of the source, or none where it is zero, and tells it beside the name of
   -- the file.
   --
   is
      use type glib.Gint;

      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      the_Source.Get_Bounds (Start, the_End);
      the_Source.Remove_Tag (line_Tag, Start, the_End);

      source_Line := (if Line in 1 .. Natural (the_Source.Get_Line_Count) then Line else 0);

      if source_Line /= 0
      then
         the_Source.Get_Iter_At_Line (Start, glib.Gint (source_Line) - 1);
         the_End := Start;
         gtk.Text_Iter.Forward_Line (the_End, Ignored);

         the_Source.Apply_Tag (line_Tag, Start, the_End);
      end if;

      source_Label.Set_Text (to_String (source_Filename) & (if source_Line /= 0 then ", line" & source_Line'Image else ""));
   end mark_source_Line;



   procedure mark_Soon;     -- Ahead of their bodies, which need what comes after show_Source.
   procedure warn_Soon;



   procedure forget_Marks
   --
   -- Those of the source, which is about to show another file, or none.
   --
   is
   begin
      source_Marks   .clear;
      marked_Lines   .clear;
      marked_Names   .clear;
      derived_Classes.clear;
      marks_Headers   := null_unbounded_String;
      marks_Signature := null_unbounded_String;
      source_Unseen.clear;
      unseen_Done := False;
   end forget_Marks;



   messages_Part : saved_Options.Fraction := 0.0;     -- How far down its panes to put the divider of the messages, as they are first mapped.
   source_Part   : saved_Options.Fraction := 0.0;     -- How far across the divider of the source was when it was last shown.



   function part_of (Position, Size : in glib.Gint) return saved_Options.Fraction
   --
   -- How far a divider at Position is along panes of Size, or 0.0 where they have none.
   --
   is
      use type glib.Gint;
   begin
      return (if Size > 0 then saved_Options.Fraction (Float'Min (Float'Max (Float (Position) / Float (Size), 0.0), 1.0))
                          else 0.0);
   end part_of;



   procedure show_Source (Filename : in String;   Line : in Natural := 0)
   --
   -- Shows the file beside the editor, at the Line, which is marked. The Line is zero for none,
   -- so for the start of the file, and beyond the last line for its end. The file is read again
   -- each time, as it may have been written since. An Ada file is coloured as Ada.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint,
               saved_Options.Fraction;

      Start   : Gtk_Text_Iter;
      Scroll  : glib.Main.G_Source_Id;
      pragma Unreferenced (Scroll);
   begin
      source_Time := ada.Directories.Modification_Time (Filename);     -- Ahead of reading it, so that a change while it is read is seen.
      source_Size := ada.Directories.Size              (Filename);

      the_Source.Set_Text (to_UTF_8 (text_File.load (Filename)));
      fit_Numbers (source_View);

      source_Filename := to_unbounded_String (Filename);
      uses_Read       := False;
      source_Uses .clear;
      source_Trail.clear;
      forget_Marks;

      apply_Syntax (the_Source, of_Ada => is_Ada_File (Filename));

      declare
         Marked : constant Boolean := Line in 1 .. Natural (the_Source.Get_Line_Count);
      begin
         if    Line = 0     then   the_Source.Get_Start_Iter   (Start);
         elsif not Marked   then   the_Source.Get_End_Iter     (Start);
         else                      the_Source.Get_Iter_At_Line (Start, glib.Gint (Line) - 1);
         end if;

         mark_source_Line (if Marked then Line else 0);
         the_Source.Place_Cursor (Start);

         source_Label.Set_Tooltip_Text (Filename & ", which may be read but not edited here");
      end;

      if not source_Box.Get_Visible
      then
         source_Box.Show;
         source_Panes.Set_Position (if source_Part > 0.0 then glib.Gint (Float (source_Part) * Float (source_Panes.Get_Allocated_Width))     -- As it was last,
                                                         else source_Panes.Get_Allocated_Width / 2);                                    -- else half to each.
      end if;

      Scroll := glib.Main.Idle_Add (scroll_Source'Access);     -- Left until idle, as Gtk has yet to lay the text out.
      mark_Soon;
      warn_Soon;

      if Searched = in_Source     -- The find bar searches the new text, from the line.
      then
         wrap_Note := null_unbounded_String;
         place_at_Selection;
         find_Matches;
      end if;

   exception
      when E : others =>
         show_Status ("Unable to show '" & Filename & "': " & ada.Exceptions.exception_Message (E));
   end show_Source;



   procedure check_Source
   is
      use type ada.Calendar.Time,
               ada.Directories.File_Size;

      Filename : constant String := to_String (source_Filename);
   begin
      if        not source_Box.Get_Visible
        or else the_Generator.is_Running
        or else Filename = ""
        or else not ada.Directories.exists (Filename)
      then
         return;
      end if;

      if        ada.Directories.Modification_Time (Filename) /= source_Time
        or else ada.Directories.Size              (Filename) /= source_Size
      then
         declare
            Marked : constant Natural := source_Line;
            Cursor : gtk.Text_Iter.Gtk_Text_Iter;
         begin
            the_Source.Get_Iter_At_Mark (Cursor, the_Source.Get_Insert);

            show_Source (Filename, Line => Natural (gtk.Text_Iter.Get_Line (Cursor)) + 1);     -- At the line of its cursor,
            mark_source_Line (Marked);                                                            -- with the line marked which was, or none.
         end;
      end if;

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error =>     -- As where it goes meanwhile.
         null;
   end check_Source;



   procedure show_Source (the_Place : in Message.Place)
   --
   -- Of the file which the place is in, at its line, or at its end where the place is that.
   --
   is
   begin
      show_Source (place_File (the_Place), Line => (if the_Place.Line = 0 then Natural'Last
                                                                           else the_Place.Line));
   end show_Source;



   procedure show_warned_Source
   --
   -- Shows the place which the warning selected in the messages is about, while the source is
   -- shown, so that it follows the warnings as they are gone to. A place in the interface file
   -- is not gone to, as the editor is the user's.
   --
   is
      Cursor : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if        not source_Box.Get_Visible
        or else not the_Messages.Get_Has_Selection
      then
         return;
      end if;

      the_Messages.Get_Iter_At_Mark (Cursor, the_Messages.Get_Insert);

      declare
         the_Place : constant Message.Place := Message.Place_of (message_At (Cursor));
      begin
         if         the_Place.Length > 0
           and then not is_Edited (place_File (the_Place))
           and then Filenames.is_Readable (place_File (the_Place))
         then
            show_Source (the_Place);
         end if;
      end;
   end show_warned_Source;



   procedure close_Source
   --
   -- Lets go of its text, too, which may be large, but keeps where its divider is, for the next
   -- time that it is shown.
   --
   is
   begin
      if Searched = in_Source
      then
         search_in (in_Text);
      end if;

      source_Part := part_of (source_Panes.Get_Position, source_Panes.Get_Allocated_Width);
      source_Box.Hide;
      the_Source.Set_Text ("");
      source_Uses .clear;
      source_Trail.clear;
      forget_Marks;
      uses_Read := False;
      text_View.Grab_Focus;
   end close_Source;



   procedure read_source_Uses
   --
   -- What the source declares, unless that is read already. It is read but once for each file
   -- shown, as that takes a while for a large header (1.6 s for simdjson.h).
   --
   is
      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if not uses_Read
      then
         the_Source.Get_Bounds (Start, the_End);
         source_Uses := Declaration.Uses (the_Source.Get_Text (Start, the_End, Include_Hidden_Chars => True));
         uses_Read   := True;
      end if;
   end read_source_Uses;



   function source_Line_at (Offset : in Integer) return Positive
   --
   -- The line of the source which the Offset is on, or its cursor where that is -1.
   --
   is
      use type glib.Gint;

      Site : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if Offset >= 0
      then   the_Source.Get_Iter_At_Offset (Site, glib.Gint (Offset));
      else   the_Source.Get_Iter_At_Mark   (Site, the_Source.Get_Insert);
      end if;

      return Positive (gtk.Text_Iter.Get_Line (Site) + 1);
   end source_Line_at;



   function declaration_Line (Name : in String;   Line : in Positive) return Natural
   --
   -- That which a declaration of the Name begins at, in the source, as seen from the Line, or
   -- else that of a '#define' of the macro of the Name. Zero where there is none but at the Line.
   --
   is
      Found : Natural;
   begin
      read_source_Uses;
      Found := Declaration.declared_At (Name, Line, source_Uses);

      if Found = 0
      then
         declare
            Start   : gtk.Text_Iter.Gtk_Text_Iter;
            the_End : gtk.Text_Iter.Gtk_Text_Iter;
         begin
            the_Source.Get_Bounds (Start, the_End);
            Found := Declaration.defined_At (Name, Line, the_Source.Get_Text (Start, the_End, Include_Hidden_Chars => True));
         end;
      end if;

      return Found;
   end declaration_Line;



   function last_Part (Name : in String) return String
   --
   -- The Name less its scopes, as 'f' of 'foo::Bar::f'.
   --
   is
      use ada.Strings.fixed;

      Colons : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
   begin
      return (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));
   end last_Part;



   function name_Site (Name : in String;   Line : in Positive) return gtk.Text_Iter.Gtk_Text_Iter
   --
   -- Where the last part of the Name is, as a word, on the Line of the source or on one of those
   -- after it, as the name of a template comes after its parameters. The start of the Line where
   -- it is not found.
   --
   is
      use
           ada.Strings,
           ada.Strings.fixed;

      use type glib.Gint;

      Word    : constant String  := last_Part (Name);
      Start   :          gtk.Text_Iter.Gtk_Text_Iter;
      the_End :          gtk.Text_Iter.Gtk_Text_Iter;
      Ignored :          Boolean;
   begin
      the_Source.Get_Iter_At_Line (Start, glib.Gint (Line) - 1);
      the_End := Start;
      gtk.Text_Iter.Forward_Lines (the_End, 20, Ignored);

      declare
         Text  : constant String := the_Source.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         From  :          Positive := Text'First;
         Found :          Natural;
         Count :          Natural  := 0;     -- Of the characters ahead of it, as a letter of UTF-8 may be of more than one byte.
         Site  :          gtk.Text_Iter.Gtk_Text_Iter := Start;
      begin
         if Word = ""
         then
            return Start;
         end if;

         loop
            Found := Index (Text, Word, From);
            exit when Found = 0;

            if         (Found = Text'First                  or else not Header.is_Word (Text (Found - 1)))
              and then (Found + Word'Length > Text'Last     or else not Header.is_Word (Text (Found + Word'Length)))
            then
               for Each of Text (Text'First .. Found - 1)
               loop
                  if Character'Pos (Each) not in 16#80# .. 16#BF#     -- Not a byte which goes on from the one before.
                  then
                     Count := Count + 1;
                  end if;
               end loop;

               gtk.Text_Iter.Forward_Chars (Site, glib.Gint (Count), Ignored);
               return Site;
            end if;

            From := Found + 1;
         end loop;
      end;

      return Start;
   end name_Site;



   procedure go_to_Declaration (Name : in String;   Line : in Positive)
   --
   -- Puts the source's cursor at the Name, which the Line declares, marks its line, and scrolls
   -- to it. Where the cursor was, and the line which was marked, are kept for Alt+Left.
   --
   is
      use type glib.Gint;

      Cursor : gtk.Text_Iter.Gtk_Text_Iter;
      Site   : constant gtk.Text_Iter.Gtk_Text_Iter := name_Site (Name, Line);
      Scroll : glib.Main.G_Source_Id;
      pragma Unreferenced (Scroll);
   begin
      the_Source.Get_Iter_At_Mark (Cursor, the_Source.Get_Insert);
      source_Trail.append (source_Place' (Cursor => Natural (gtk.Text_Iter.Get_Offset (Cursor)),
                                          Line   => source_Line));

      mark_source_Line (Positive (gtk.Text_Iter.Get_Line (Site) + 1));
      the_Source.Place_Cursor (Site);
      source_View.Grab_Focus;

      Scroll := glib.Main.Idle_Add (scroll_Source'Access);     -- Once Gtk has laid out the text so far.
      show_Status ("Line" & Positive'Image (source_Line) & " declares " & Name & ". Alt+Left goes back.");
   end go_to_Declaration;



   procedure go_Back
   --
   -- To where the latest declaration was gone to from.
   --
   is
      use type glib.Gint;

      Last   : constant source_Place := source_Trail.last_Element;
      Cursor : gtk.Text_Iter.Gtk_Text_Iter;
      Scroll : glib.Main.G_Source_Id;
      pragma Unreferenced (Scroll);
   begin
      source_Trail.delete_Last;
      mark_source_Line (Last.Line);

      the_Source.Get_Iter_At_Offset (Cursor, glib.Gint (Last.Cursor));
      the_Source.Place_Cursor (Cursor);

      Scroll := glib.Main.Idle_Add (scroll_Source'Access);
   end go_Back;



   procedure know (Filename : in String)
   --
   -- Reads the header, unless it is known already and has not been written since. Of a module
   -- with 128 headers (podofo), they are read in 0.12 s; simdjson.h alone in 1.6 s.
   --
   is
      use type ada.Calendar.Time;

      Time : constant ada.Calendar.Time := ada.Directories.Modification_Time (Filename);
   begin
      if        not known_Headers.contains (Filename)
        or else known_Headers (Filename).Time /= Time
      then
         declare
            Text : constant String := to_UTF_8 (text_File.load (Filename));     -- As the source shows it, so that its lines and names fit.
         begin
            known_Headers.include (Filename, known_Header' (Time     => Time,
                                                            Text     => to_unbounded_String (Text),
                                                            Plain    => to_unbounded_String (Header.without_Comments (Text)),     -- 0.3 s for simdjson.h.
                                                            the_Uses => Declaration.Uses (Text)));
         end;
      end if;
   end know;



   type known_Names is
      record
         Time  : ada.Calendar.Time;            -- When the header had last been written, as it was read,
         Names : Header.Name_Set;              -- and the macros which it defines.
      end record;

   package Names_Maps is new ada.Containers.indefinite_ordered_Maps (String, known_Names);

   known_Macros : Names_Maps.Map;     -- By the absolute names of the headers which an interface file includes or imports.



   function macros_In (Filename : in String) return Header.Name_Set
   --
   -- Those which the header of the Filename defines (Header.defined_Names), as it was last
   -- written.
   --
   is
      use type ada.Calendar.Time;

      Time : constant ada.Calendar.Time := ada.Directories.Modification_Time (Filename);
   begin
      if        not known_Macros.contains (Filename)
        or else known_Macros (Filename).Time /= Time
      then
         known_Macros.include (Filename, known_Names' (Time  => Time,
                                                       Names => Header.defined_Names (text_File.load (Filename))));
      end if;

      return known_Macros (Filename).Names;
   end macros_In;



   function  Macros_ahead  is new Module.Macros_ahead  (Names_in => macros_In);
   procedure Macros_before is new Module.Macros_before (Names_in => macros_In);



   procedure dim_Unseen
   --
   -- Dims the lines of the source, a header, which swig4ada does not see as it reads it where
   -- the interface file, as it is edited, first includes or imports it (Macros_before), and keeps
   -- the part which each is within, for the source's tooltip. None is dimmed where the interface
   -- file does not come to the header, and an interface file is not read so, as SWIG passes over
   -- the code of its blocks. Anew only where the header, or the macros which may be defined ahead
   -- of it, have changed.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint,
               Header.Known_Macros;

      Source  : constant String  := to_String (source_Filename);
      Options : constant String  := options_Entry.Get_Text;
      Folder  : constant String  := (if the_Filename = "" then ada.Directories.current_Directory
                                                         else ada.Directories.containing_Directory (to_String (the_Filename)));
      is_CPP  : constant Boolean := Compiler.is_CPP (Options);
      Found   :          Boolean := False;
      Ahead   :          Header.Known_Macros;
      Start   :          Gtk_Text_Iter;
      the_End :          Gtk_Text_Iter;
   begin
      if not Module.is_Interface (Source)
      then
         Macros_before (whole_Text (the_Text), Source, Folder, Options, swig_Library_Folder, Found, Ahead);
      end if;

      if         unseen_Done
        and then Found  = unseen_Found
        and then is_CPP = unseen_CPP
        and then Ahead  = unseen_Ahead
      then
         return;
      end if;

      unseen_Done  := True;
      unseen_Found := Found;
      unseen_CPP   := is_CPP;
      unseen_Ahead := Ahead;

      the_Source.Get_Bounds (Start, the_End);
      the_Source.Remove_Tag (unseen_Tag, Start, the_End);
      source_Unseen.clear;

      if not Found
      then
         return;
      end if;

      declare
         Unseen : constant Header.Unseen_Lines := Header.unseen_Parts (text_File.load (Source), is_CPP, Ahead);
         First  :          Natural             := 0;     -- Of the lines not seen which the latest is among.
      begin
         for Line in Unseen'Range
         loop
            if         Unseen (Line).Part /= 0
              and then First = 0
            then
               First := Line;
            end if;

            if         First /= 0
              and then (Line = Unseen'Last or else Unseen (Line + 1).Part = 0)     -- The last of them.
            then
               the_Source.Get_Iter_At_Line (Start, glib.Gint (First) - 1);

               if Line < Natural (the_Source.Get_Line_Count)
               then
                  the_Source.Get_Iter_At_Line (the_End, glib.Gint (Line));
               else
                  the_Source.Get_End_Iter (the_End);
               end if;

               the_Source.Apply_Tag (unseen_Tag, Start, the_End);
               First := 0;
            end if;
         end loop;

         source_Unseen.replace_Element (Unseen);
      end;

   exception
      when E : others =>
         show_Status ("Unable to dim the lines of the source which swig4ada does not see: " & ada.Exceptions.exception_Message (E));
   end dim_Unseen;



   type site_Kind is (Declared, Defined, Named);     -- How a header has a name: by a declaration, by the '#define' of a macro, or but as a word.

   type Site is
      record
         Filename    : unbounded_String;          -- The absolute name of the header which has a name, empty for none,
         Line        : Natural   := 0;            -- the line which has it,
         Kind        : site_Kind := Declared;     -- how,
         Found       : unbounded_String;          -- and the name as the header has it, with the scopes of its declaration.
         Looked_up   : unbounded_String;          -- The name which was looked up: that asked for, or the one which a macro renames to it.
         has_Headers : Boolean   := False;        -- The interface file has headers to look in.
      end record;


   function bound_Headers return Filenames.Vector
   --
   -- The headers which the interface file binds, as it is edited, then those which it imports:
   -- those which declare what its directives name.
   --
   is
      use ada.Directories;

      Filename : constant String := (if the_Filename = "" then compose (current_Directory, "untitled.i")     -- Where its files are looked for.
                                                          else to_String (the_Filename));
   begin
      return Module.Headers_of (Filename, Options => options_Entry.Get_Text,
                                          Text    => whole_Text (the_Text));
   end bound_Headers;



   function plain_Site (Name : in String;   Headers : in Filenames.Vector) return Site
   --
   -- Where the Headers, as bound_Headers gives them, declare the Name, as the interface file
   -- names it; else where one of them defines the macro of the Name; else the first line of one
   -- which has it as a word, as where a macro declares it.
   --
   is
      Best      : Declaration.Match;
      best_File : unbounded_String;
      Line      : Natural;
   begin
      for Each of Headers     -- The one which fits best, of those of every header, as the first which fits may leave out a scope which a later one has.
      loop
         know (Each);

         declare
            use type Declaration.Fit;

            This : constant Declaration.Match := Declaration.declared_In (Name, known_Headers (Each).the_Uses);
         begin
            if This.Fit > Best.Fit
            then
               Best        := This;
               best_File   := to_unbounded_String (Each);
            end if;
         end;
      end loop;

      if Best.Line /= 0
      then
         return (Filename    => best_File,
                 Line        => Best.Line,
                 Kind        => Declared,
                 Found       => Best.Name,
                 has_Headers => True,
                 others      => <>);
      end if;

      for Each of Headers
      loop
         Line := Declaration.defined_At (Name, Line => Positive'Last,     -- From after the last line, so the first.
                                               Text => to_String (known_Headers (Each).Text));
         if Line /= 0
         then
            return (to_unbounded_String (Each), Line, Defined, Found => to_unbounded_String (Name), has_Headers => True, others => <>);
         end if;
      end loop;

      for Each of Headers
      loop
         Line := Declaration.named_At (Name, Plain => to_String (known_Headers (Each).Plain));

         if Line /= 0
         then
            return (to_unbounded_String (Each), Line, Named, Found => to_unbounded_String (Name), has_Headers => True, others => <>);
         end if;
      end loop;

      return (Filename    => null_unbounded_String,
              Line        => 0,
              Kind        => Declared,
              Found       => null_unbounded_String,
              has_Headers => not Headers.is_Empty,
              others      => <>);
   end plain_Site;



   -- The names which the macros of the headers rename, as swig4ada reads the headers, in the
   -- order which an interface file comes to them, each with the macros which those before it
   -- define (Macro), as learn_Renaming last read them.
   --
   type Renaming is
      record
         Key      : unbounded_String;        -- The options, and each header, by its name, its time and the macros which the interface file defines ahead of it.
         Seen     : Macro.Name_Maps.Map;     -- Of each name which a macro renames, that which swig4ada sees in its place,
         Declared : Macro.Name_Maps.Map;     -- and back, to the first of them.
      end record;

   the_Renaming : Renaming;

   most_Renamed : constant := 2_000_000;     -- Bytes of a header, beyond which its macros are not read, as simdjson.h (11 MB) takes 0.75 s to read for what swig4ada sees of it in the debug mode.


   function no_Names (File : in String) return Header.Name_Set
   --
   -- None, of a header, so that the macros which may be defined ahead of one are those of the
   -- options and of the interface file alone, as those of the headers are read in order.
   --
   is
      pragma Unreferenced (File);
   begin
      return Header.Name_Sets.Empty_Set;
   end no_Names;



   procedure learn_Renaming (Text : in String;   Folder  : in String;
                                                 Options : in String)
   --
   -- Reads the macros of the headers which the Text of an interface file in the Folder,
   -- generated with the Options, includes or imports, for the_Renaming, unless it has them
   -- already. Each header is read as swig4ada sees it (Header.as_Seen), with the macros of the
   -- options, of the interface file ahead of it, and of the headers before it, as ICU's
   -- uvernum.h has three ways to rename a function, of which the macros which uconfig.h defines
   -- leave one: a macro which may be defined, but only in a part which is not seen, is not. A
   -- header larger than most_Renamed is passed over.
   --
   is
      use ada.Characters.latin_1;
      use type ada.Directories.File_Size;

      type Reached is
         record
            File  : unbounded_String;
            Ahead : Header.Known_Macros;
         end record;

      package Reached_Vectors is new ada.Containers.Vectors (Positive, Reached);

      is_CPP  : constant Boolean := Compiler.is_CPP (Options);
      Files   : Reached_Vectors.Vector;
      Key     : unbounded_String := to_unbounded_String (Options);
      Defined : Macro.Definitions;


      procedure take (File : in String;   Ahead : in Header.Known_Macros)
      is
      begin
         Files.append (Reached' (to_unbounded_String (File), Ahead));
         append (Key,   LF & File & HT & ada.Calendar.Formatting.Image (ada.Directories.Modification_Time (File), Include_Time_Fraction => True)
                      & HT & Ahead.is_Whole'Image & Ahead.CPP_Version'Image & Ahead.C_Version'Image & HT);

         for Each of Ahead.Names
         loop
            append (Key, Each & " ");
         end loop;
      end take;

      procedure walk is new Module.for_each_Header (Names_in => no_Names,
                                                    take     => take);
   begin
      walk (Text, Folder, Options, swig_Library_Folder);

      if Key = the_Renaming.Key
      then
         return;
      end if;

      for Each of Files
      loop
         declare
            File  : constant String              := to_String (Each.File);
            Ahead :          Header.Known_Macros := Each.Ahead;
         begin
            if ada.Directories.Size (File) <= most_Renamed
            then
               Ahead.Names := Macro.defined_Names (Defined);     -- With the few of the options and the interface file, rather than these into those.
               Ahead.Names.union (Each.Ahead.Names);
               Macro.add (Header.as_Seen (text_File.load (File), is_CPP, Ahead), To => Defined);
            end if;
         end;
      end loop;

      the_Renaming := (Key      => Key,
                       Seen     => Macro.Renamings (Defined),
                       Declared => <>);

      for Each in the_Renaming.Seen.Iterate
      loop
         if not the_Renaming.Declared.contains (Macro.Name_Maps.Element (Each))
         then
            the_Renaming.Declared.insert (Macro.Name_Maps.Element (Each), Macro.Name_Maps.Key (Each));
         end if;
      end loop;
   end learn_Renaming;



   procedure learn_Renaming
   --
   -- For the interface file, as it is edited.
   --
   is
      use ada.Directories;

      Filename : constant String := (if the_Filename = "" then compose (current_Directory, "untitled.i")     -- Where its files are looked for.
                                                          else to_String (the_Filename));
   begin
      learn_Renaming (whole_Text (the_Text), Folder  => containing_Directory (Filename),
                                             Options => options_Entry.Get_Text);
   end learn_Renaming;



   function last_Renamed (Name : in String;   Map : in Macro.Name_Maps.Map) return String
   --
   -- The Name, with its last part as the Map of the_Renaming has it, where it has it, else "".
   --
   is
      Last : constant String := last_Part (Name);
   begin
      return (if Map.contains (Last) then Name (Name'First .. Name'Last - Last'Length) & Map (Last)
                                     else "");
   end last_Renamed;



   function declaration_Site (Name : in String;   Headers : in Filenames.Vector) return Site
   --
   -- That of plain_Site, but where that finds no declaration of the Name, and a macro of the
   -- headers renames another name to it, which swig4ada sees in its place (the_Renaming), as
   -- ICU's 'u_errorName' to 'u_errorName_78', or gmp's 'mpz_add' to '__gmpz_add', that of the
   -- declaration of the other, where it has one. Looked_up is the name which is found.
   --
   is
      Result : Site := plain_Site (Name, Headers);
   begin
      Result.Looked_up := to_unbounded_String (Name);

      if        Result.Line = 0
        or else Result.Kind /= Declared
      then
         learn_Renaming;

         declare
            Declared_as : constant String := last_Renamed (Name, the_Renaming.Declared);
         begin
            if Declared_as /= ""
            then
               declare
                  This : Site := plain_Site (Declared_as, Headers);
               begin
                  if         This.Line /= 0
                    and then This.Kind = Declared
                  then
                     This.Looked_up := to_unbounded_String (Declared_as);
                     return This;
                  end if;
               end;
            end if;
         end;
      end if;

      return Result;
   end declaration_Site;



   function near_Names (Name : in String;   Headers : in Filenames.Vector) return Declaration.near_Vectors.Vector
   --
   -- Those which the Headers, as bound_Headers gives them, declare near the Name.
   --
   is
      Result : Declaration.near_Vectors.Vector;
   begin
      for Each of Headers
      loop
         know (Each);
         Declaration.add_near_Names (Name, the_Uses => known_Headers (Each).the_Uses,
                                           Plain    => to_String (known_Headers (Each).Plain),
                                           To       => Result);
      end loop;

      return Result;
   end near_Names;



   procedure remove_Check_Messages
   --
   -- Those of the latest check of the names, which a new one replaces.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      for Line in reverse 0 .. the_Messages.Get_Line_Count - 1
      loop
         the_Messages.Get_Iter_At_Line (Start, Line);
         the_End := Start;

         if not Ends_Line (the_End)
         then
            Forward_To_Line_End (the_End, Ignored);
         end if;

         if Directive.is_of_Check (the_Messages.Get_Text (Start, the_End, Include_Hidden_Chars => True))
         then
            Forward_Line (the_End, Ignored);     -- With its line end.
            the_Messages.Delete (Start, the_End);
         end if;
      end loop;
   end remove_Check_Messages;



   function directive_Label (the_Named : in Directive.Named;   Text : in String) return String
   --
   -- The directive, as the Text of the interface file has it, on one line, as a menu shows it.
   --
   is
      Whole : constant String  := Text (the_Named.Whole.First .. the_Named.Whole.Last);
      Ends  : constant Natural := ada.Strings.fixed.Index (Whole, [1 => ada.Characters.latin_1.LF]);
   begin
      return (if Ends = 0 then Whole
                          else ada.Strings.fixed.Trim (Whole (Whole'First .. Ends - 1), ada.Strings.Right) & " ...");
   end directive_Label;



   function source_Lines (Name : in String;   the_Site : in Site;
                                               Source   : in String) return Declaration.line_Vectors.Vector
   --
   -- Those of the Source, a header which is known, which have the Name, as the lookup of a name
   -- finds it, at the_Site of it which declaration_Site gives: each declaration of it where a
   -- header declares it, as of each overload of a function, else that of the '#define' of its
   -- macro, or of the first line which has it as a word, where the Source is the header which
   -- has that. Of the name which a macro renames to the Name, where the_Site is of that.
   --
   is
      Looked : constant String := (if the_Site.Looked_up = "" then Name else to_String (the_Site.Looked_up));
   begin
      if the_Site.Line = 0
      then
         return [];

      elsif the_Site.Kind = Declared
      then
         declare
            use type Declaration.Fit;

            Here : constant Declaration.Fit := Declaration.declared_In (Looked, known_Headers (Source)                       .the_Uses).Fit;
            Best : constant Declaration.Fit := Declaration.declared_In (Looked, known_Headers (to_String (the_Site.Filename)).the_Uses).Fit;
         begin
            if         Here = Declaration.Partly     -- It leaves out outer scopes of the Name, which another header has whole, so it is not of the Name.
              and then Best > Declaration.Partly
            then
               return [];
            end if;
         end;

         return Declaration.declaring_Lines (Looked, known_Headers (Source).the_Uses);

      elsif to_String (the_Site.Filename) = Source
      then
         return [the_Site.Line];

      else
         return [];
      end if;
   end source_Lines;



   function derived_Names (Name : in String;   Headers : in Filenames.Vector) return Filenames.Vector
   --
   -- The Name of a member of a class, as it is in each class which the Headers derive from that
   -- class, and from those, as a directive on a member acts on it in them too, as the SWIG manual
   -- tells of '%ignore' and '%rename': 'geo::Circle::area' for 'geo::Shape::area'.
   --
   is
      use ada.Strings.fixed;

      Colons  : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
      Classes :          Filenames.Vector;
      Result  :          Filenames.Vector;
      Next    :          Positive := 1;
   begin
      if Colons = 0
      then
         return Result;
      end if;

      Classes.append (Name (Name'First .. Colons - 1));

      while Next <= Natural (Classes.Length)
      loop
         if not derived_Classes.contains (Classes (Next))     -- They are kept, as many names are of one class: 0.6 s for 300 of podofo, else.
         then
            declare
               Derived : Filenames.Vector;
            begin
               for Each of Headers
               loop
                  know (Each);
                  Derived.append (Declaration.derived_From (Classes (Next), known_Headers (Each).the_Uses));
               end loop;

               derived_Classes.insert (Classes (Next), Derived);
            end;
         end if;

         for Derived of derived_Classes (Classes (Next))
         loop
            if not Classes.contains (Derived)
            then
               Classes.append (Derived);
               Result .append (Derived & "::" & last_Part (Name));
            end if;
         end loop;

         Next := Next + 1;
      end loop;

      return Result;
   end derived_Names;



   function derived_Lines (the_Named : in Directive.Named;   Names   : in Directive.named_Vectors.Vector;
                                                              Headers : in Filenames.Vector;
                                                              Header  : in String) return Declaration.line_Vectors.Vector
   --
   -- Those of the Header, one of the Headers, which declare the member that the directive, one of
   -- the Names, names, in the classes which are derived from its class, as it acts on those too,
   -- but for those where a directive of their own takes its place.
   --
   is
      Result : Declaration.line_Vectors.Vector;
   begin
      for Derived of derived_Names (to_String (the_Named.Name), Headers)     -- Anew each time, as another directive may now name it, and the classes are kept.
      loop
         if not Directive.names_Member (Names, Derived, the_Named.Kind)
         then
            Result.append (Declaration.declaring_Lines (Derived, known_Headers (Header).the_Uses));
         end if;
      end loop;

      return Result;
   end derived_Lines;



   function mark_Names (Unused : in Boolean) return Boolean
   --
   -- Marks the names of the source which the directives of the interface file act on, as it is
   -- edited: those which '%ignore' leaves out are struck through, and those which another acts
   -- on are underlined. A directive on a member of a class marks it in the classes derived from
   -- that too, as SWIG gives them its directives (Swig_name_object_inherit), but for those which
   -- a directive of their own names. Only where the source is a header which the interface file
   -- binds or imports, and anew only where those headers, or the names of the directives, have
   -- changed. The lines of each name, and the classes derived from each class, are kept until
   -- another file is shown, or the headers change. The lines which swig4ada does not see are
   -- dimmed first (dim_Unseen).
   -- False is returned, so as to be called but once.
   --
   is
      use gtk.Text_Iter;

      use type Directive.named_Kind;

      Text      : constant String                         := whole_Text (the_Text);
      Names     : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Headers   : constant Filenames.Vector               := bound_Headers;
      Source    : constant String                         := to_String (source_Filename);
      is_Bound  :          Boolean                        := False;
      Bound     :          unbounded_String;
      Signature :          unbounded_String;
      Start     :          Gtk_Text_Iter;
      the_End   :          Gtk_Text_Iter;
      Ignored   :          Boolean;
   begin
      marks_Pending := False;

      if        not source_Box.Get_Visible
        or else is_Ada_File (Source)
      then
         return False;
      end if;

      dim_Unseen;

      for Each of Headers
      loop
         append (Bound, Each & "|");
         is_Bound := is_Bound or else Each = Source;
      end loop;

      for Each of Names
      loop
         append (Signature, Each.Kind'Image & " " & Each.Name & "|");
      end loop;

      Signature := Bound & "#" & Signature;

      if Signature = marks_Signature
      then
         return False;
      end if;

      if Bound /= marks_Headers     -- So the names may be declared elsewhere.
      then
         marked_Lines   .clear;
         marked_Names   .clear;
         derived_Classes.clear;
         marks_Headers := Bound;
      end if;

      marks_Signature := Signature;

      the_Source.Get_Bounds (Start, the_End);
      the_Source.Remove_Tag (ignored_Tag, Start, the_End);
      the_Source.Remove_Tag (acted_Tag,   Start, the_End);
      source_Marks.clear;

      if not is_Bound
      then
         return False;
      end if;

      know (Source);

      for Each of Names
      loop
         declare
            Name : constant String := to_String (Each.Name);
         begin
            if not marked_Lines.contains (Name)
            then
               declare
                  the_Site : constant Site := declaration_Site (Name, Headers);
               begin
                  marked_Lines.insert (Name, source_Lines (Name, the_Site, Source));

                  if the_Site.Looked_up /= Name
                  then
                     marked_Names.insert (Name, to_String (the_Site.Looked_up));
                  end if;
               end;
            end if;

            declare
               Looked : constant String := (if marked_Names.contains (Name) then marked_Names (Name) else Name);     -- As the header has it.
               Word   : constant String := last_Part (Looked);
               Lines  :          Declaration.line_Vectors.Vector := marked_Lines (Name);
            begin
               for Line of derived_Lines (Each, Names, Headers, Source)
               loop
                  if not Lines.contains (Line)
                  then
                     Lines.append (Line);
                  end if;
               end loop;

               for Line of Lines
               loop
                  Start   := name_Site (Looked, Line);
                  the_End := Start;
                  Forward_Chars (the_End, Word'Length, Ignored);     -- A name is of ASCII.

                  if the_Source.Get_Text (Start, the_End, Include_Hidden_Chars => True) = Word     -- Else it was not found on the line, nor after it.
                  then
                     the_Source.Apply_Tag ((if Each.Kind = Directive.Ignore then ignored_Tag else acted_Tag), Start, the_End);
                     source_Marks.append (source_Mark' (First => Natural (Get_Offset (Start)),
                                                        Last  => Natural (Get_Offset (the_End)),
                                                        Kind  => Each.Kind,
                                                        Name  => Each.Name,
                                                        Line  => Each.Line));
                  end if;
               end loop;
            end;
         end;
      end loop;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to mark the names of the source: " & ada.Exceptions.exception_Message (E));
         return False;
   end mark_Names;



   procedure mark_Soon
   --
   -- Once idle, and once for all the changes made meanwhile.
   --
   is
      Marking : glib.Main.G_Source_Id;
      pragma Unreferenced (Marking);
   begin
      if         not marks_Pending
        and then source_Box.Get_Visible
      then
         marks_Pending := True;
         Marking       := Idle_Sources.Idle_Add (mark_Names'Access,
                                                 Data     => True,
                                                 Priority => glib.Main.Priority_Default_Idle);
      end if;
   end mark_Soon;



   procedure find_Acted (the_Named : in     Directive.Named;
                         Names     : in     Directive.named_Vectors.Vector;
                         Headers   : in     Filenames.Vector;
                         Sites     :    out acted_Site_Vectors.Vector;
                         Kind      :    out Directive.acted_Kind)
   --
   -- The places of the Headers which have what the directive, one of the Names, acts on, as the
   -- marks of the source have them, by header and then by line, and how they have it.
   --
   is
      Name     : constant String := to_String (the_Named.Name);
      the_Site : constant Site   := declaration_Site (Name, Headers);     -- Which reads each header.


      function is_Before (Left, Right : in acted_Site) return Boolean
      is (Left.Line < Right.Line);

      package Sorting is new acted_Site_Vectors.Generic_Sorting ("<" => is_Before);

   begin
      Sites.clear;

      Kind := (case the_Site.Kind
               is
                  when Declared => Directive.Declared,
                  when Defined  => Directive.Defined,
                  when Named    => Directive.Mentioned);

      for Each of Headers
      loop
         declare
            Filename : constant unbounded_String := to_unbounded_String (Each);
            Own      : constant Declaration.line_Vectors.Vector := source_Lines (Name, the_Site, Each);
            Found    :          acted_Site_Vectors.Vector;
         begin
            for Line of Own
            loop
               Found.append (acted_Site' (Filename, Line, Derived => False));
            end loop;

            for Line of derived_Lines (the_Named, Names, Headers, Each)
            loop
               if not Own.contains (Line)
               then
                  Found.append (acted_Site' (Filename, Line, Derived => True));
               end if;
            end loop;

            Sorting.sort (Found);
            Sites.append (Found);
         end;
      end loop;
   end find_Acted;



   function acted_Places (Sites : in acted_Site_Vectors.Vector) return Directive.acted_Vectors.Vector
   --
   -- As the note of a directive tells of them, by the simple names of their headers.
   --
   is
      Result : Directive.acted_Vectors.Vector;
   begin
      for Each of Sites
      loop
         Result.append (Directive.Acted' (Header  => to_unbounded_String (ada.Directories.simple_Name (to_String (Each.Filename))),
                                          Line    => Each.Line,
                                          Derived => Each.Derived));
      end loop;

      return Result;
   end acted_Places;



   function directive_at_Cursor (Text : in String;   Names : in Directive.named_Vectors.Vector) return Natural
   --
   -- The index among the Names, of the Text, of the directive whose name the editor's cursor is
   -- on, or just after, or zero for none.
   --
   is
      Cursor : gtk.Text_Iter.Gtk_Text_Iter;
      Offset : Natural;
      Byte   : Positive := Text'Last + 1;     -- Which the character at the Offset begins at, as the text is of UTF-8.
      Count  : Natural  := 0;
   begin
      the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);
      Offset := Natural (gtk.Text_Iter.Get_Offset (Cursor));

      for Each in Text'Range
      loop
         if Character'Pos (Text (Each)) not in 16#80# .. 16#BF#     -- Not a byte which goes on with a character.
         then
            if Count = Offset
            then
               Byte := Each;
               exit;
            end if;

            Count := Count + 1;
         end if;
      end loop;

      for Index in Names.first_Index .. Names.last_Index
      loop
         if Byte in Names (Index).Place.First .. Names (Index).Place.Last + 1
         then
            return Index;
         end if;
      end loop;

      return 0;
   end directive_at_Cursor;



   function Key_of (the_Named : in Directive.Named) return String
   is (the_Named.Kind'Image & " " & to_String (the_Named.Name) & the_Named.Line'Image);



   function is_Own (Name : in String;   Text : in String) return Boolean
   --
   -- Whether the interface file, of the Text, seems to declare the Name itself, as by '%inline',
   -- as 'Check names' tells.
   --
   is (Declaration.named_At (last_Part (Name), Directive.own_Text (Text)) /= 0);



   function the_Note (Unused : in Boolean) return Boolean
   --
   -- Tells in the status what the directive whose name the cursor rests on acts on, once for
   -- each directive which it comes to, and clears the status of it as the cursor leaves, unless
   -- the status shows something else by then.
   -- False is returned, so as to be called but once.
   --
   is
      Text  : constant String                         := whole_Text (the_Text);
      Names : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Index : constant Natural                        := directive_at_Cursor (Text, Names);
      Key   : constant String                         := (if Index = 0 then "" else Key_of (Names (Index)));
   begin
      note_Timer := glib.Main.No_Source_Id;

      if Key = noted_Key
      then
         return False;
      end if;

      noted_Key := to_unbounded_String (Key);

      if note_Held
      then
         note_Held := False;

      elsif Index = 0
      then
         if         note_Shown /= ""
           and then status_Label.Get_Text = to_String (note_Shown)
         then
            show_Status ("");
         end if;

         note_Shown := null_unbounded_String;

      else
         declare
            Headers : constant Filenames.Vector := bound_Headers;
            Sites   :          acted_Site_Vectors.Vector;
            Kind    :          Directive.acted_Kind;
         begin
            if not Headers.is_Empty
            then
               find_Acted (Names (Index), Names, Headers, Sites, Kind);

               note_Shown := to_unbounded_String (Directive.Note (Names (Index), Places => acted_Places (Sites),
                                                                                 Kind   => Kind,
                                                                                 is_Own => Sites.is_Empty and then is_Own (to_String (Names (Index).Name), Text)));
               show_Status (to_String (note_Shown));
            end if;
         end;
      end if;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to tell what the directive acts on: " & ada.Exceptions.exception_Message (E));
         return False;
   end the_Note;



   procedure note_Soon
   --
   -- Once the cursor rests, a third of a second after it last moved or the text last changed,
   -- so that a name is not looked up at each key as it is typed.
   --
   is
      use type glib.Main.G_Source_Id;
   begin
      if note_Timer /= glib.Main.No_Source_Id
      then
         glib.Main.Remove (note_Timer);
      end if;

      note_Timer := Idle_Sources.Timeout_Add (Interval => 300,     -- Milliseconds.
                                              Func     => the_Note'Access,
                                              Data     => True);
   end note_Soon;



   procedure hold_Note
   --
   -- So that the note which is to come is not given, as the status tells of an edit which put
   -- the cursor on a name.
   --
   is
      use type glib.Main.G_Source_Id;
   begin
      note_Held := note_Timer /= glib.Main.No_Source_Id;
   end hold_Note;



   procedure show_Declaration (Filename : in String;   Line : in Positive;
                                                        Name : in String;
                                                        Note : in String)
   --
   -- Shows the header beside the editor, with the source's cursor at the Name on the Line, so
   -- that its menu goes on from there, and tells the Note. What the header declares is not read
   -- again, for the menu of the source.
   --
   is
   begin
      show_Source (Filename, Line => Line);
      know        (Filename);     -- In case it has been written since it was looked in.

      source_Uses := known_Headers (Filename).the_Uses;
      uses_Read   := True;

      the_Source.Place_Cursor (name_Site (Name, Line));
      show_Status (Note);
   end show_Declaration;



   procedure show_Acted (Forward : in Boolean)
   --
   -- Shows beside the editor the next of the places which have what the directive whose name
   -- the cursor is on acts on, or the one before, going round, while the cursor is on it.
   --
   is
      Text  : constant String                         := whole_Text (the_Text);
      Names : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Index : constant Natural                        := directive_at_Cursor (Text, Names);
   begin
      if Index = 0
      then
         show_Status ("F12 shows what a directive acts on, as %ignore does: put the cursor on the name which it has.");
         return;
      end if;

      declare
         the_Named : Directive.Named renames Names (Index);

         Name      : constant String := to_String (the_Named.Name);
         Key       : constant String := Key_of (the_Named);
         Kind      :          Directive.acted_Kind;
      begin
         if         Key = acted_Key
           and then not acted_Sites.is_Empty
         then
            acted_Index := (if    Forward                                     then acted_Index mod Natural (acted_Sites.Length) + 1
                            elsif acted_Index <= 1                            then Natural (acted_Sites.Length)
                            else                                                   acted_Index - 1);
         else
            declare
               Headers : constant Filenames.Vector := bound_Headers;
            begin
               if Headers.is_Empty
               then
                  show_Status ("This file binds no header to look " & Name & " up in.");
                  return;
               end if;

               find_Acted (the_Named, Names, Headers, acted_Sites, Kind);
            end;

            if acted_Sites.is_Empty
            then
               acted_Key := null_unbounded_String;
               show_Status (Directive.Note (the_Named, Places => [],
                                                       Kind   => Kind,
                                                       is_Own => is_Own (Name, Text)));
               return;
            end if;

            acted_Key   := to_unbounded_String (Key);
            acted_Index := (if Forward then 1 else Natural (acted_Sites.Length));
         end if;

         declare
            use ada.Strings,
                ada.Strings.fixed;

            the_Site : constant acted_Site := acted_Sites (acted_Index);
            Count    : constant Natural    := Natural (acted_Sites.Length);
            Filename : constant String     := to_String (the_Site.Filename);
         begin
            show_Declaration (Filename, the_Site.Line,
                              Name => Name,
                              Note =>   ada.Directories.simple_Name (Filename) & " line" & the_Site.Line'Image
                                      & (if Count = 1 then ", which " else ", " & trim (acted_Index'Image, Left) & " of the" & Count'Image & " which ")
                                      & "the %" & ada.Characters.handling.to_Lower (the_Named.Kind'Image) & " of " & Name & " acts on"
                                      & (if the_Site.Derived then ", in a derived class." else ".")
                                      & (if Count = 1 then "" else " F12 goes on, Shift+F12 back."));
         end;
      end;
   end show_Acted;



   type source_Warning is
      record
         Line    : Positive;              -- That of the source which a message is about,
         Message : glib.Gint;             -- the line of the messages which has it, from zero,
         Text    : unbounded_String;      -- and the message.
      end record;

   package source_Warning_Vectors is new ada.Containers.Vectors (Positive, source_Warning);



   function file_Warnings (Source : in String;   last_Line : in Natural) return source_Warning_Vectors.Vector
   --
   -- The messages which are about the Source, a file of an absolute name, in their order, but
   -- for those which tell of progress, so that its errors are among them. One which is about the
   -- end of the file is of its last_Line, or is left out where that is zero.
   --
   is
      use ada.Strings.fixed;

      use type glib.Gint;

      Messages : constant String := whole_Text (the_Messages);
      Result   :          source_Warning_Vectors.Vector;
      First    :          Positive  := Messages'First;
      Last     :          Natural;
      Line     :          glib.Gint := 0;
   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => ada.Characters.latin_1.LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Text : constant String := Messages (First .. Last);
         begin
            if not Message.is_Progress (Text)
            then
               declare
                  the_Place : constant Message.Place := Message.Place_of (Text);
               begin
                  if         the_Place.Length > 0
                    and then place_File (the_Place) = Source
                    and then (the_Place.Line /= 0 or last_Line /= 0)
                  then
                     Result.append (source_Warning' (Line    => (if the_Place.Line = 0 then last_Line
                                                                                       else the_Place.Line),
                                                     Message => Line,
                                                     Text    => to_unbounded_String (Text)));
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
         Line  := Line + 1;
      end loop;

      return Result;
   end file_Warnings;



   function source_Warnings return source_Warning_Vectors.Vector
   --
   -- Those of the file that the source shows.
   --
   is (file_Warnings (to_String (source_Filename),   last_Line => Natural (the_Source.Get_Line_Count)));



   function mark_Warnings (Unused : in Boolean) return Boolean
   --
   -- Marks each line of the source which a message of the latest run is about, but those which
   -- tell of progress, once the run has ended, so that a header shows what swig4ada could not
   -- bind. None is marked while a run goes on. False is returned, so as to be called but once.
   --
   is
      use type glib.Gint;

      Start   : gtk.Text_Iter.Gtk_Text_Iter;
      the_End : gtk.Text_Iter.Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      warns_Pending := False;

      if not source_Box.Get_Visible
      then
         return False;
      end if;

      the_Source.Get_Bounds (Start, the_End);
      the_Source.Remove_Tag (warned_Tag, Start, the_End);

      if the_Generator.is_Running     -- Its messages are marked once it ends, rather than read again at each tick: 8,767 lines for podofo.
      then
         return False;
      end if;

      for Each of source_Warnings
      loop
         if Each.Line <= Natural (the_Source.Get_Line_Count)
         then
            the_Source.Get_Iter_At_Line (Start, glib.Gint (Each.Line) - 1);
            the_End := Start;
            gtk.Text_Iter.Forward_Line (the_End, Ignored);

            the_Source.Apply_Tag (warned_Tag, Start, the_End);
         end if;
      end loop;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to mark the warnings in the source: " & ada.Exceptions.exception_Message (E));
         return False;
   end mark_Warnings;



   procedure warn_Soon
   --
   -- Once idle, and once for all the messages which have come meanwhile.
   --
   is
      Marking : glib.Main.G_Source_Id;
      pragma Unreferenced (Marking);
   begin
      if         not warns_Pending
        and then source_Box.Get_Visible
      then
         warns_Pending := True;
         Marking       := Idle_Sources.Idle_Add (mark_Warnings'Access,
                                                 Data     => True,
                                                 Priority => glib.Main.Priority_Default_Idle);
      end if;
   end warn_Soon;



   package Unseen_Maps is new ada.Containers.indefinite_ordered_Maps (String, Header.Unseen_Lines,
                                                                      "<", Header."=");

   type unseen_Site is
      record
         Line   : Natural := 0;              -- The first line of a header which has a name, where swig4ada sees none of them, else 0,
         Within : Header.Unseen_Line;        -- the part which it is within,
         Part   : unbounded_String;          -- and the directive which begins that, as the header has it.
      end record;


   function unseen_At (Name : in String;   the_Site : in     Site;
                                           Parts    : in out Unseen_Maps.Map) return unseen_Site
   --
   -- Where the header of the_Site of the Name, as declaration_Site gives it, has the Name only
   -- in parts which swig4ada does not see, as it reads the header where the interface file, as
   -- it is edited, first comes to it (Macros_before): at each declaration, else at the line of
   -- the_Site, as the marks of the source find it (source_Lines). The Parts of each header are
   -- kept, for the other names of a check.
   --
   is
      Filename : constant String                          := to_String (the_Site.Filename);
      Lines    : constant Declaration.line_Vectors.Vector := source_Lines (Name, the_Site, Filename);
   begin
      if Lines.is_Empty
      then
         return (others => <>);
      end if;

      if not Parts.contains (Filename)
      then
         declare
            Options : constant String := options_Entry.Get_Text;
            Found   : Boolean;
            Ahead   : Header.Known_Macros;
         begin
            Macros_before (whole_Text (the_Text), Filename, Folder  => ada.Directories.containing_Directory (to_String (the_Filename)),
                                                            Options => Options,
                                                            Library => swig_Library_Folder,
                                                            Found   => Found,
                                                            Result  => Ahead);
            Parts.insert (Filename, (if Found then Header.unseen_Parts (to_String (known_Headers (Filename).Text), Compiler.is_CPP (Options), Ahead)
                                              else Header.Unseen_Lines' (1 .. 0 => <>)));
         end;
      end if;

      declare
         Unseen : Header.Unseen_Lines renames Parts.constant_Reference (Filename);
      begin
         for Line of Lines
         loop
            if        Line not in Unseen'Range
              or else Unseen (Line).Part = 0
            then
               return (others => <>);
            end if;
         end loop;

         declare
            Text  : constant String  := to_String (known_Headers (Filename).Text);
            First : Positive         := Text'First;     -- Of the line of the directive of the part.
            Last  : Natural;
         begin
            for Each in 2 .. Unseen (Lines.first_Element).Part
            loop
               First := ada.Strings.fixed.Index (Text, [1 => ada.Characters.latin_1.LF], From => First) + 1;
            end loop;

            Last := ada.Strings.fixed.Index (Text (First .. Text'Last), [1 => ada.Characters.latin_1.LF]);
            Last := (if Last = 0 then Text'Last else Last - 1);

            return (Line   => Lines.first_Element,
                    Within => Unseen (Lines.first_Element),
                    Part   => to_unbounded_String (ada.Strings.fixed.Trim (Text (First .. Last), ada.Strings.Both)));
         end;
      end;
   end unseen_At;



   procedure check_Names (Before  : in     String;
                          Done    : in     String;
                          Quiet   : in     Boolean;
                          Missing :    out Natural)
   --
   -- Lists the names which the directives of the interface file act on, as it is edited, but
   -- which neither the headers which it binds nor the interface file itself declare, as where a
   -- name is misspelt or the library has changed it, so that the directive does nothing; and
   -- tells how many are Missing. So too are those which a header declares only in parts which
   -- swig4ada does not see (unseen_At), as of '#ifdef _WIN32', and those which a macro renames
   -- (the_Renaming), where the macro is not defined ahead of the directive, so that swig4ada
   -- reads the directive's name as it is, but the declaration by the name which the macro
   -- makes: where it is, the directive is expanded too, and acts. The files which it includes
   -- but which swig4ada would not find are listed ahead, as what they declare is not looked
   -- in; meanwhile no directive is offered to be removed for want of a near name, nor is a
   -- name told of as renamed. The messages of an earlier check are replaced, but
   -- those of a run of swig4ada, or of a compiler, on the interface file are kept, ahead.
   --
   -- Unless Quiet, as after such a run, what is found is told of in the status, as is why none
   -- can be checked, and the first name listed is selected. What is Before is told of ahead of
   -- what is found, as what was done to the interface file, and the messages which are Done,
   -- as of what was changed, are put ahead of those of the check.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      LF : constant Character := ada.Characters.latin_1.LF;

      Text    : constant String                         := whole_Text (the_Text);
      Names   : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Own     : constant String                         := Directive.own_Text (Text);
      Headers : constant Filenames.Vector               := bound_Headers;
      Checked : constant Directive.named_Vectors.Vector := (if Headers.is_Empty then Directive.named_Vectors.Empty_Vector     -- None where no header
                                                                                else Names);                                 -- is found.
      First   :          glib.Gint;                                                     -- The line of the messages which those of the check begin at.
      Unfound :          Module.inclusion_Vectors.Vector;                               -- The files which it includes, but which are not found.
      Parts   :          Unseen_Maps.Map;                                               -- Of each header, those which swig4ada does not see,
      Unseen  :          Natural := 0;                                                  -- and how many names are only in those.
      Renamed :          Natural := 0;                                                  -- How many a macro renames after their directives.


      procedure tell (Status : in String)
      is
      begin
         if not Quiet
         then
            show_Status (Before & Status);
         end if;
      end tell;

   begin
      Missing := 0;

      if the_Filename = ""
      then
         tell ("Save the interface file first, so that the messages can name it.");
         return;
      end if;

      for Each of Module.Inclusions_in (Text)
      loop
         if Module.included_File (to_String (Each.Name), Folder  => ada.Directories.containing_Directory (to_String (the_Filename)),
                                                         Options => options_Entry.Get_Text,
                                                         Library => swig_Library_Folder) = ""
         then
            Unfound.append (Each);
         end if;
      end loop;

      if         Headers.is_Empty
        and then Unfound.is_Empty
      then
         tell ("This file binds no header to look the names of its directives up in.");
         return;
      end if;

      if the_Filename = run_Filename     -- The messages are of a run on the interface file, which are kept.
      then
         remove_Check_Messages;
      else
         the_Messages.Set_Text ("");
         has_Context := False;
      end if;

      declare
         the_End : Gtk_Text_Iter;
      begin
         the_Messages.Get_End_Iter (the_End);

         if not Starts_Line (the_End)     -- The last of a run may have no line end.
         then
            add_Message ([1 => LF]);
         end if;
      end;

      First      := the_Messages.Get_Line_Count - 1 + glib.Gint (ada.Strings.fixed.Count (Done, [1 => LF]));
      run_Folder := to_unbounded_String (ada.Directories.containing_Directory (to_String (the_Filename)));     -- Which the messages name the file from.
      add_Message (Done);
      sure_Changes   .clear;
      gone_Changes   .clear;
      renamed_Changes.clear;
      learn_Renaming;

      for Each of Unfound
      loop
         add_Message (Directive.not_Found (ada.Directories.simple_Name (to_String (the_Filename)), Line => Each.Line,
                                                                                                  Kind => to_String (Each.Directive),
                                                                                                  Name => to_String (Each.Name)) & LF);
      end loop;

      if         Names.is_Empty     -- As when the last of them has been removed.
        and then Unfound.is_Empty
      then
         tell ("No directive of this file names a declaration, as %ignore, %rename, %warnfilter, %feature and %newobject do.");
         return;
      end if;

      for Each of Checked
      loop
         declare
            Name : constant String := to_String (Each.Name);
         begin
            if Declaration.named_At (last_Part (Name), Own) = 0     -- As far as can be told, the interface file does not declare it itself, as by '%inline'.
            then
               declare
                  the_Site : constant Site := declaration_Site (Name, Headers);
               begin
                  if the_Site.Line = 0     -- Nor does a header.
                  then
                     Missing := Missing + 1;
                     add_Message (Directive.not_Declared (ada.Directories.simple_Name (to_String (the_Filename)), Each) & LF);

                     declare
                        Near : constant Declaration.near_Vectors.Vector := near_Names (Name, Headers);
                     begin
                        if Natural (Near.Length) = 1
                        then
                           sure_Changes.append (Directive.Change' (Name => Each.Name,
                                                                   Line => Each.Line,
                                                                   To   => Near.first_Element.Name));

                        elsif      Near.is_Empty
                          and then Unfound.is_Empty     -- Else what it names may be declared in a file which is not found.
                        then
                           gone_Changes.append (Directive.Change' (Name => Each.Name,
                                                                   Line => Each.Line,
                                                                   To   => null_unbounded_String));
                        end if;
                     end;

                  else
                     declare
                        the_Unseen : constant unseen_Site := unseen_At (Name, the_Site, Parts);
                        Seen_as    : constant String      := (if         the_Site.Looked_up = Name     -- Not where it is the name which swig4ada sees,
                                                                and then the_Site.Kind      = Declared     -- nor where it is but a macro, as of a constant ('#define CURLE_FTP_PARTIAL_FILE CURLE_PARTIAL_FILE'),
                                                                and then the_Unseen.Line    = 0            -- nor where swig4ada does not see the declaration, as png's 'png_benign_error' without pnglibconf.h, which is told of below.
                                                              then last_Renamed (Name, the_Renaming.Seen)
                                                              else "");
                        Ahead      :          Header.Known_Macros;
                     begin
                        if Seen_as /= ""
                        then
                           Ahead := Macros_ahead (Text, Each.Line, Folder  => ada.Directories.containing_Directory (to_String (the_Filename)),
                                                                   Options => options_Entry.Get_Text,
                                                                   Library => swig_Library_Folder);
                        end if;

                        if         Seen_as /= ""
                          and then Ahead.is_Whole
                          and then not Ahead.Names.contains (last_Part (Name))     -- Else swig4ada expands the directive's name too.
                        then
                           Renamed := Renamed + 1;
                           renamed_Changes.append (Directive.Change' (Name => Each.Name,
                                                                      Line => Each.Line,
                                                                      To   => to_unbounded_String (Seen_as)));
                           add_Message (Directive.renamed_Message (ada.Directories.simple_Name (to_String (the_Filename)), Each,
                                                                   Seen => Seen_as) & LF);

                        elsif the_Unseen.Line /= 0
                        then
                           Unseen := Unseen + 1;
                           add_Message (Directive.not_Seen (ada.Directories.simple_Name (to_String (the_Filename)), Each,
                                                            Header    => ada.Directories.simple_Name (to_String (the_Site.Filename)),
                                                            Line      => the_Unseen.Line,
                                                            Part      => to_String (the_Unseen.Part),
                                                            Part_Line => the_Unseen.Within.Part) & LF);
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;
      end loop;

      declare
         Summary : constant String := Directive.Summary (Names   => Natural (Names  .Length),
                                                         Headers => Natural (Headers.Length),
                                                         Missing => Missing,
                                                         Sure    => Natural (sure_Changes.Length),
                                                         Unfound => Natural (Unfound.Length),
                                                         Unseen  => Unseen,
                                                         Renamed => Renamed);
         Start   : Gtk_Text_Iter;
         the_End : Gtk_Text_Iter;
         Ignored : Boolean;
      begin
         if        not Quiet
           or else Missing > 0
           or else Unseen  > 0
           or else Renamed > 0
           or else not Unfound.is_Empty
         then
            add_Message (Summary & LF);
         end if;

         tell (Summary);

         if         not Quiet
           and then (Missing > 0 or Unseen > 0 or Renamed > 0 or not Unfound.is_Empty)     -- The first, which the messages are scrolled to, once idle, and which F8 goes on from.
         then
            the_Messages.Get_Iter_At_Line (Start, First);
            the_End := Start;
            Forward_To_Line_End (the_End, Ignored);
            the_Messages.Select_Range (Ins => Start, Bound => the_End);
         end if;
      end;

   exception
      when E : others =>
         if Quiet
         then   add_Message ("Unable to check the names of the directives: " & ada.Exceptions.exception_Message (E) & LF);
         else   show_Error  ("Unable to check the names." & LF & ada.Exceptions.exception_Message (E));
         end if;
   end check_Names;



   procedure check_Names (Before : in String := "";
                          Done   : in String := "")
   is
      Ignored : Natural;
   begin
      check_Names (Before, Done, Quiet => False, Missing => Ignored);
   end check_Names;



   procedure on_Check (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      check_Names;
   end on_Check;



   function included_At (Offset : in Integer) return String
   --
   -- The name of the file which the line of the text at the Offset, or at the cursor where it
   -- is -1, includes or imports, by a directive or by the preprocessor. "" when it names none.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      if Offset < 0
      then   the_Text.Get_Iter_At_Mark   (Start, the_Text.Get_Insert);
      else   the_Text.Get_Iter_At_Offset (Start, glib.Gint (Offset));
      end if;

      Set_Line_Offset (Start, 0);
      the_End := Start;

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Ignored);
      end if;

      declare
         Line : constant String := the_Text.Get_Text (Start, the_End);
      begin
         return   Module.Name_in (Line, "%include")     -- Of which one at most is not empty.
                & Module.Name_in (Line, "%import")
                & Module.Name_in (Line, "#include");
      end;
   end included_At;



   procedure go_to (the_Place : in Message.Place)
   --
   -- Moves the cursor to the place, when it is in the interface file. Else the file which it is
   -- in is shown beside the editor, at the place.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Filename : constant String := place_File (the_Place);
      Site     : Gtk_Text_Iter;
   begin
      if not is_Edited (Filename)
      then
         if Filenames.is_Readable (Filename)
         then
            show_Status ("");     -- As it may tell of an earlier place which was not gone to.
            show_Source (the_Place);
         else
            show_Status ("That message is about '" & to_String (the_Place.Filename) & "', which can not be read.");
         end if;

         return;
      end if;

      if the_Place.Line = 0
      then   the_Text.Get_End_Iter     (Site);
      else   the_Text.Get_Iter_At_Line (Site, glib.Gint (the_Place.Line) - 1);
      end if;

      the_Text.Place_Cursor (Site);
      reveal_Cursor;
      show_Status ("");     -- As it may tell of an earlier place which was not gone to.
   end go_to;



   -------------
   --- Inserting
   --

   function Characters_in (Text : in String) return glib.Gint
   --
   -- The Text is of UTF-8, as Gtk counts by character.
   --
   is
      Count : glib.Gint := 0;

      use type glib.Gint;
   begin
      for Each of Text
      loop
         if Character'Pos (Each) not in 16#80# .. 16#BF#     -- Not a byte which goes on with a character.
         then
            Count := Count + 1;
         end if;
      end loop;

      return Count;
   end Characters_in;



   function Name_in (Buffer : in Gtk_Text_Buffer;   Offset : in Integer) return String
   --
   -- The name of the Buffer's text at the Offset, or at its cursor where that is -1, or that
   -- which is selected there, on one line. "" when there is none.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Site       : Gtk_Text_Iter;
      line_Start : Gtk_Text_Iter;
      line_End   : Gtk_Text_Iter;
      First      : Gtk_Text_Iter;     -- Of what is selected.
      Last       : Gtk_Text_Iter;
      Ignored    : Boolean;
   begin
      if Offset >= 0
      then   Buffer.Get_Iter_At_Offset (Site, glib.Gint (Offset));
      else   Buffer.Get_Iter_At_Mark   (Site, Buffer.Get_Insert);
      end if;

      line_Start := Site;
      line_End   := Site;
      Set_Line_Offset (line_Start, 0);

      if not Ends_Line (line_End)
      then
         Forward_To_Line_End (line_End, Ignored);
      end if;

      Buffer.Get_Selection_Bounds (First, Last, Ignored);

      declare
         Line     : constant String   := Buffer.Get_Text (line_Start, line_End);
         Index    : constant Positive := Positive (Get_Line_Index (Site) + 1);
         Selected : constant String   := (if         Buffer.Get_Has_Selection
                                            and then Get_Line (First) = Get_Line (Last)
                                            and then (Offset < 0 or else (Offset in Integer (Get_Offset (First)) .. Integer (Get_Offset (Last))))
                                          then Buffer.Get_Text (First, Last)
                                          else "");
      begin
         return (if Selected /= ""
                 then Directive.Name_at (Selected, Index => Selected'Last + 1)
                 else Directive.Name_at (Line,     Index));
      end;
   end Name_in;



   max_Same : constant := 1_000;     -- The most places of a name which are marked, so that a common one does not slow the editor.


   function mark_Same (Unused : in Boolean) return Boolean
   --
   -- Marks each place of the name at the editor's cursor, or of that which is selected on a
   -- line, as a whole word, where the text has more than one of them and no more than max_Same,
   -- so that the directives which name it are seen at a glance. False is returned, so as to be
   -- called but once.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
   begin
      same_Timer := glib.Main.No_Source_Id;

      the_Text.Get_Bounds (Start, the_End);
      the_Text.Remove_Tag (same_Tag, Start, the_End);

      declare
         Name : constant String := Name_in (the_Text, Offset => -1);
      begin
         if Name = ""
         then
            return False;
         end if;

         declare
            Matches : constant Search.Match_Vector := Search.Matches_in (whole_Text (the_Text), Name, match_Case  => True,
                                                                                                      whole_Words => True);
         begin
            if Natural (Matches.Length) in 2 .. max_Same
            then
               for Each of Matches
               loop
                  the_Text.Get_Iter_At_Offset (Start,   glib.Gint (Each.Offset));
                  the_Text.Get_Iter_At_Offset (the_End, glib.Gint (Each.Offset + Each.Length));
                  the_Text.Apply_Tag          (same_Tag, Start, the_End);
               end loop;
            end if;
         end;
      end;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to mark the name at the cursor: " & ada.Exceptions.exception_Message (E));
         return False;
   end mark_Same;



   procedure same_Soon
   --
   -- Once the cursor rests, a third of a second after it last moved or the text last changed,
   -- as the note does.
   --
   is
      use type glib.Main.G_Source_Id;
   begin
      if same_Timer /= glib.Main.No_Source_Id
      then
         glib.Main.Remove (same_Timer);
      end if;

      same_Timer := Idle_Sources.Timeout_Add (Interval => 300,     -- Milliseconds.
                                              Func     => mark_Same'Access,
                                              Data     => True);
   end same_Soon;



   type Characters is
      record
         Found : Boolean   := False;     -- Whether there are any,
         First : glib.Gint := 0;         -- the offset of the first, as Gtk counts by character,
         Last  : glib.Gint := 0;         -- and that of the one after the last.
      end record;

   type bracket_Places is
      record
         Own   : Characters;     -- The bracket at a cursor,
         Match : Characters;     -- and that which it pairs with.
      end record;


   function cursor_Brackets (Buffer : in Gtk_Text_Buffer) return bracket_Places
   --
   -- Syntax.Brackets_at the cursor of the Buffer, the editor's or the source's, of those which
   -- apply_Syntax read as it last coloured it.
   --
   is
      use type glib.Gint;

      Cursor   : gtk.Text_Iter.Gtk_Text_Iter;
      Index    : Positive;
      the_Pair : Syntax.Bracket_Pair;


      function to_Characters (the_Bracket : in Syntax.Bracket) return Characters
      is (if the_Bracket.First = 0 then (others => <>)
                                   else (Found => True,
                                         First => glib.Gint (the_Bracket.First) - 1,
                                         Last  => glib.Gint (the_Bracket.Last)));

   begin
      Buffer.Get_Iter_At_Mark (Cursor, Buffer.Get_Insert);
      Index := Natural (gtk.Text_Iter.Get_Offset (Cursor)) + 1;     -- As the brackets count characters from 1.

      if Buffer = the_Text
      then   the_Pair := Syntax.Brackets_at (text_Brackets,   Index);     -- Not by a conditional expression, which would copy the
      else   the_Pair := Syntax.Brackets_at (source_Brackets, Index);     -- brackets, as many as 600,000 of them (simdjson.h).
      end if;

      return (Own   => to_Characters (the_Pair.Own),
              Match => to_Characters (the_Pair.Match));
   end cursor_Brackets;



   source_Marked : bracket_Places;     -- The brackets of the source which were marked last.


   function mark_Brackets (Unused : in Boolean) return Boolean
   --
   -- Marks the bracket at the cursor of the editor, and of the source where that is shown, or
   -- the '%{' or '%}' of a block of code, and that which it pairs with, else it alone, in red,
   -- where it has none, as an unclosed '%{', which takes in the rest of the file. Where the text
   -- is yet to be coloured, its brackets are yet to be read, and colour_Text marks them. False
   -- is returned, so as to be called but once.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;


      procedure mark (Buffer : in Gtk_Text_Buffer;   Places : in bracket_Places)
      is
         procedure mark (Place : in Characters;   Tag : in gtk.Text_Tag.Gtk_Text_Tag)
         is
         begin
            if Place.Found
            then
               Buffer.Get_Iter_At_Offset (Start,   Place.First);
               Buffer.Get_Iter_At_Offset (the_End, Place.Last);
               Buffer.Apply_Tag          (Tag, Start, the_End);
            end if;
         end mark;

      begin
         mark (Places.Own,   (if Places.Match.Found then bracket_Tag else unpaired_Tag));
         mark (Places.Match, bracket_Tag);
      end mark;


      procedure unmark (Place : in Characters)     -- Of the source.
      is
      begin
         if Place.Found
         then
            the_Source.Get_Iter_At_Offset (Start,   Place.First);     -- Past the end of another file shown since, it is the end.
            the_Source.Get_Iter_At_Offset (the_End, Place.Last);
            the_Source.Remove_Tag         (bracket_Tag,  Start, the_End);
            the_Source.Remove_Tag         (unpaired_Tag, Start, the_End);
         end if;
      end unmark;

   begin
      brackets_Pending := False;

      if colour_Pending
      then
         return False;
      end if;

      the_Text.Get_Bounds (Start, the_End);     -- The whole of the editor's text, whose marks move as it is edited, and which is small.
      the_Text.Remove_Tag (bracket_Tag,  Start, the_End);
      the_Text.Remove_Tag (unpaired_Tag, Start, the_End);
      mark (the_Text, cursor_Brackets (the_Text));

      if source_Box.Get_Visible
      then
         unmark (source_Marked.Own);     -- But the marks of the source, which is not edited, as to unmark the whole of
         unmark (source_Marked.Match);   -- simdjson.h, of 11 MB, takes 15 ms.

         source_Marked := cursor_Brackets (the_Source);
         mark (the_Source, source_Marked);
      end if;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to mark the brackets at the cursor: " & ada.Exceptions.exception_Message (E));
         return False;
   end mark_Brackets;



   procedure brackets_Soon
   --
   -- Before Gtk next draws the text, so that the marks keep up with the cursor, and once for all
   -- that it moved meanwhile.
   --
   is
      Marking : glib.Main.G_Source_Id;
      pragma Unreferenced (Marking);
   begin
      if not brackets_Pending
      then
         brackets_Pending := True;
         Marking          := Idle_Sources.Idle_Add (mark_Brackets'Access,
                                                    Data     => True,
                                                    Priority => glib.Main.Priority_High_Idle);     -- Gtk draws at a lower priority.
      end if;
   end brackets_Soon;



   procedure go_to_Bracket
   --
   -- Of Ctrl+]: puts the cursor of the source, where that has the focus, else of the editor,
   -- ahead of the bracket which that at the cursor pairs with, so that a second goes back.
   --
   is
      View   : constant Gtk_Text_View   := (if source_View.Has_Focus then source_View else text_View);
      Buffer : constant Gtk_Text_Buffer := View.Get_Buffer;
      Places : constant bracket_Places  := cursor_Brackets (Buffer);
      Site   :          gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if not Places.Own.Found
      then
         show_Status ("The cursor is at no bracket, nor at the '%{' or '%}' of a block of code.");

      elsif not Places.Match.Found
      then
         show_Status ("The bracket at the cursor has no pair.");

      else
         Buffer.Get_Iter_At_Offset (Site, Places.Match.First);
         Buffer.Place_Cursor (Site);
         View.Scroll_To_Mark (Buffer.Get_Insert, Within_Margin => 0.1,     -- Not at the edge, as it may be far.
                                                 Use_Align     => False,
                                                 Xalign        => 0.0,
                                                 Yalign        => 0.0);
      end if;
   end go_to_Bracket;



   function source_Name (Offset : in Integer) return String
   --
   -- What a directive is to name, for the name of the source at the Offset, or at its cursor
   -- where that is -1, or which is selected there: that of a declaration is given its scopes.
   -- "" when there is none.
   --
   is
      Name : constant String := Name_in (the_Source, Offset);
   begin
      if Name = ""
      then
         return "";
      end if;

      read_source_Uses;

      return Declaration.qualified (Name, Line     => source_Line_at (Offset),
                                          the_Uses => source_Uses);
   end source_Name;



   procedure insert (the_Directive : in Directive.Item;   Offset : in Integer;
                                                         Name   : in String)
   --
   -- Puts the directive on a line of its own at the Offset, or at the cursor where it is -1,
   -- with the Name, or with its example where that is "", and selects what is to be typed over.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Site       : Gtk_Text_Iter;
      line_Start : Gtk_Text_Iter;
      line_End   : Gtk_Text_Iter;
      First      : Gtk_Text_Iter;     -- Of what is selected, once it is put in.
      Last       : Gtk_Text_Iter;
      Ignored    : Boolean;
   begin
      if Offset >= 0
      then   the_Text.Get_Iter_At_Offset (Site, glib.Gint (Offset));
      else   the_Text.Get_Iter_At_Mark   (Site, the_Text.Get_Insert);
      end if;

      line_Start := Site;
      line_End   := Site;
      Set_Line_Offset (line_Start, 0);

      if not Ends_Line (line_End)
      then
         Forward_To_Line_End (line_End, Ignored);
      end if;

      declare
         Line          : constant String              := the_Text.Get_Text (line_Start, line_End);
         Index         : constant Positive            := Positive (Get_Line_Index (Site) + 1);
         the_Insertion : constant Directive.Insertion := Directive.filled (the_Directive, Name);
         Text          : constant String              := to_UTF_8 (to_String (the_Insertion.Text));
         Lines         :          String renames Text (Text'First .. Text'Last - 1);     -- Less the end of the last.
         Start         :          glib.Gint;
      begin
         the_Text.begin_User_Action;     -- So that all of it is undone at once.

         case Directive.Place_for (Line, Index)
         is
            when Directive.Before =>
               Start := Get_Offset (line_Start);
               the_Text.Insert (line_Start, Text);

            when Directive.Within =>
               Start := Get_Offset (line_Start);
               the_Text.Delete (line_Start, line_End);     -- Its blanks.
               the_Text.Insert (line_Start, Lines);

            when Directive.After =>
               Start := Get_Offset (line_End) + 1;
               the_Text.Insert (line_End, ada.Characters.latin_1.LF & Lines);
         end case;

         the_Text.end_User_Action;

         if the_Insertion.First = 0
         then
            the_Text.Get_Iter_At_Offset (First, Start + Characters_in (Lines));
            the_Text.Place_Cursor       (First);
         else
            the_Text.Get_Iter_At_Offset (First, Start + Characters_in (Text (Text'First .. the_Insertion.First - 1)));
            the_Text.Get_Iter_At_Offset (Last,  Start + Characters_in (Text (Text'First .. the_Insertion.Last)));
            the_Text.Select_Range       (Ins => First, Bound => Last);
         end if;
      end;

      reveal_Cursor;
      show_Status (to_String (the_Directive.Explanation));
   end insert;



   procedure on_Directive (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      the_Item : directive_Item_Record renames directive_Item_Record (Self.all);
   begin
      if the_Item.is_Named
      then
         insert (the_Item.the_Directive, the_Item.Offset, Name => to_String (the_Item.Name));

         if the_Text.Get_Has_Selection     -- There is something to be typed over.
         then
            text_View.Grab_Focus;
         end if;
      else
         insert (the_Item.the_Directive, the_Item.Offset, Name => Name_in (the_Text, the_Item.Offset));
      end if;

   exception
      when E : others =>
         show_Error ("Unable to insert the directive." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_Directive;



   procedure on_add_Headers (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Asks for headers, and puts each in the interface file by an '%include', and by an
   -- '#include' in its block of code (Module.with_Headers), as one edit. Each is named as an
   -- interface file in its folder, generated with its options, includes it (Module.include_Name).
   --
   is
      pragma Unreferenced (Self);

      use gtk.File_Chooser_Dialog;

      Dialog : Gtk_File_Chooser_Dialog;
      Chosen : Filenames.Vector;
   begin
      open_Chooser (Dialog, "Choose the headers to add to the interface file", "Add", gtk.File_Chooser.Action_Open);
      add_Filter   (Dialog, "C and C++ headers", ["*.h", "*.hh", "*.hpp", "*.hxx", "*.h++", "*.H"]);
      add_Filter   (Dialog, "All files",         ["*"]);
      run_Chooser  (Dialog, header_Folder, Chosen);

      if Chosen.is_Empty
      then
         return;
      end if;

      declare
         use type glib.Gint;

         Folder : constant String := (if the_Filename = "" then ada.Directories.current_Directory
                                                           else ada.Directories.containing_Directory (to_String (the_Filename)));
         Old    : constant String := whole_Text (the_Text);
         Names  :          Filenames.Vector;
         Listed :          unbounded_String;     -- The names, for the status.
      begin
         for Each of Chosen
         loop
            Names.append (Module.include_Name (Each, Folder, options_Entry.Get_Text));
            append (Listed, (if Listed = "" then "" else ", ") & Names.last_Element);
         end loop;

         if not is_UTF_8 (to_String (Listed))
         then
            show_Error ("The name of a header is not UTF-8 text, which is all that can be edited.");
            return;
         end if;

         declare
            Change  : constant History.Replacement := History.Difference (Old, Module.with_Headers (Old, Names));
            Start   :          gtk.Text_Iter.Gtk_Text_Iter;
            the_End :          gtk.Text_Iter.Gtk_Text_Iter;
         begin
            if Change.Deleted = 0 and Length (Change.Text) = 0
            then
               show_Status ("The interface file includes " & (if Natural (Names.Length) = 1 then "it" else "them") & " already: " & to_String (Listed) & ".");
               return;
            end if;

            the_Text.Get_Iter_At_Offset (Start,   glib.Gint (Change.Offset));
            the_Text.Get_Iter_At_Offset (the_End, glib.Gint (Change.Offset + Change.Deleted));

            the_Text.Begin_User_Action;
            the_Text.Delete (Start, the_End);
            the_Text.Insert (Start, to_String (Change.Text));
            the_Text.End_User_Action;

            show_Status ("Added " & to_String (Listed) & " by '%include' and '#include'. A header must come after those whose types it uses.");
         end;
      end;

   exception
      when E : others =>
         show_Error ("Unable to add the headers." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_add_Headers;



   function insert_Menu (Offset : in Integer;   Named : in Boolean := False;
                                                Name  : in String  := "") return gtk.Menu.Gtk_Menu
   --
   -- The directives, then a menu of the library files. Each goes in at the Offset, or at the
   -- cursor where it is -1. Where they are Named, there are only the directives which take a
   -- name, each with the Name.
   --
   is
      use
           gtk.Menu,
           gtk.Menu_Item,
           gtk.Separator_Menu_Item;

      the_Menu      : constant Gtk_Menu      := Gtk_Menu_New;
      files_Menu    : constant Gtk_Menu      := Gtk_Menu_New;
      files_Item    : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Library file");


      procedure add (the_Items : in Directive.Vector;   To : in Gtk_Menu)
      is
         last_Group : Natural := 0;     -- That of the item before, or zero for none.
      begin
         for Each of the_Items
         loop
            if not Named or else Each.Example /= ""
            then
               if         last_Group /= 0
                 and then last_Group /= Each.Group
               then
                  To.Append (Gtk_Separator_Menu_Item_New);
               end if;

               last_Group := Each.Group;

               declare
                  the_Item : constant directive_Item := new directive_Item_Record;
               begin
                  Initialize_With_Label (the_Item, to_String (Each.Label));

                  the_Item.the_Directive := Each;
                  the_Item.Offset        := Offset;
                  the_Item.is_Named      := Named;
                  the_Item.Name          := to_unbounded_String (Name);
                  the_Item.Set_Tooltip_Text (to_String (Each.Explanation));
                  the_Item.On_Activate      (on_Directive'Access);

                  To.Append (the_Item);
               end;
            end if;
         end loop;
      end add;

   begin
      add (Directive.Directives, To => the_Menu);

      if not Named
      then
         add (Directive.library_Files, To => files_Menu);

         files_Item.Set_Submenu (files_Menu);
         the_Menu.Append (Gtk_Separator_Menu_Item_New);
         the_Menu.Append (files_Item);

         declare
            headers_Item : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Headers...");
         begin
            headers_Item.Set_Tooltip_Text ("Choose headers to bind, and put in an %include of each, and an #include in the block of code, "
                                           & "named as swig4ada finds them from the folder of the interface file, with its options");
            headers_Item.On_Activate (on_add_Headers'Access);
            the_Menu.Append (headers_Item);
         end;
      end if;

      the_Menu.Show_All;
      return the_Menu;
   end insert_Menu;



   -----------
   --- Undoing
   --

   procedure apply (the_Edit : in History.Edit)
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
   begin
      the_Text.Get_Iter_At_Offset (Start, glib.Gint (the_Edit.Offset));

      case the_Edit.Kind
      is
         when History.Insertion =>
            the_Text.Insert (Start, to_String (the_Edit.Text));     -- Leaves 'Start' after the text.

         when History.Deletion =>
            the_Text.Get_Iter_At_Offset (the_End, glib.Gint (the_Edit.Offset + History.Length (the_Edit)));
            the_Text.Delete (Start, the_End);
      end case;

      the_Text.Place_Cursor (Start);
   end apply;



   procedure undo
   is
   begin
      Recording := False;
      the_History.undo (apply'Access);
      Recording := True;

      the_Text.Set_Modified (not the_History.is_Saved);
      show_History;
      reveal_Cursor;
   end undo;



   procedure redo
   is
   begin
      Recording := False;
      the_History.redo (apply'Access);
      Recording := True;

      the_Text.Set_Modified (not the_History.is_Saved);
      show_History;
      reveal_Cursor;
   end redo;



   --------------
   --- Generating
   --

   procedure set_Running (Now : in Boolean)
   --
   -- Whether swig4ada or a compiler is running, when neither may be started again.
   --
   is
   begin
      generate_Button.Set_Sensitive (not Now);
      compile_Button .Set_Sensitive (not Now);
      check_Button   .Set_Sensitive (not Now);     -- Which would clear their messages.
   end set_Running;



   procedure rid_check_Folder
   is
      use ada.Directories;
   begin
      if exists (Compiler.check_Folder)
      then
         delete_Tree (Compiler.check_Folder);
      end if;

   exception
      when others =>
         null;     -- Only a folder for scratch is left.
   end rid_check_Folder;



   procedure select_first_Error (From : in glib.Gint)
   --
   -- Of the messages from the line, so that they show it, rather than the end of all that the
   -- compilers and the linker told of it.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      for Line in From .. the_Messages.Get_Line_Count - 1
      loop
         the_Messages.Get_Iter_At_Line (Start, Line);

         if Compiler.is_Error (message_At (Start))
         then
            the_End := Start;

            if not Ends_Line (the_End)
            then
               Forward_To_Line_End (the_End, Ignored);
            end if;

            the_Messages.Select_Range (Ins => Start, Bound => the_End);     -- Which the messages are scrolled to, once idle.
            return;
         end if;
      end loop;
   end select_first_Error;



   function bound_Status return String
   --
   -- What the latest run bound, as against the run before, and what it lacks of its headers,
   -- for the status, or "" when neither is known.
   --
   is (  (if bound_Note = "" then "" else " Its specs have " & to_String (bound_Note) & ".")
       & (if unbound_Note = "" then "" else " " & to_String (unbound_Note)));



   fixing        : Boolean := False;     -- While 'Fix all' goes on, from one run to the next,
   fixing_Rounds : Natural := 0;         -- how many rounds of fixes it has made,
   edited_Rounds : Natural := 0;         -- how many of them changed the text, as one may change but the options, the libraries or the files, which undo does not take back,
   fixing_Log    : unbounded_String;     -- and what each was, as each run clears the messages,
   fixing_Built  : Boolean := False;     -- and whether the binding built at the latest of them.

   max_Rounds    : constant := 10;


   procedure fix_Soon;
   --
   -- The next round of 'Fix all', once Gtk is idle, as it is asked for at the end of a run.


   procedure end_Fixing (Built : in Boolean;   at_Most : in Boolean := False);
   --
   -- Lists the rounds after the messages, and tells whether the binding is Built, or the
   -- rounds are at their most.



   procedure finish_Compiling
   --
   -- Shows the errors, each once, and goes on with 'Fix all'.
   --
   is
      use type glib.Gint;

      Errors     : constant String    := Compiler.Errors_in (to_String (compile_Output), to_String (run_Folder));
      Count      : constant Natural   := Compiler.error_Count   (Errors);
      Missing    : constant Natural   := Compiler.missing_Count (Errors);
      spec_Count : constant Natural   := Natural (the_Plan.Specs.Length);
      body_Count : constant Natural   := Natural (the_Plan.Bodies.Length);
      is_Linked  : constant Boolean   := not the_Plan.Libraries.is_Empty;
      First      : constant glib.Gint := the_Messages.Get_Line_Count - 1;     -- The line which the errors begin on.

      its_Specs  : constant String    := (if spec_Count = 1 then "its spec" else "its" & spec_Count'Image & " specs");
      its_Bodies : constant String    := (if body_Count = 1 then "its body" else "its" & body_Count'Image & " bodies");
      Specs      : constant String    := "its wrapper" & (if spec_Count = 0 then "" else (if body_Count = 0 then " and " else ", ") & its_Specs)
                                                       & (if body_Count = 0 then "" else " and " & its_Bodies);
      Errors_are : constant String    := Count'Image & " error" & (if Count = 1 then "" else "s") & ", in the files which swig4ada wrote";
      Missing_is : constant String    := Missing'Image & (if Missing = 1 then " function or variable which it binds is" else " functions or variables which it binds are")
                                         & " not in the libraries given";
      Generated  : constant String    := (if run_Note = "" then "" else " swig4ada gave " & to_String (run_Note) & "." & bound_Status);


      function project_Note return String
      --
      -- Writes the projects of the binding, which builds, and tells of it, as a sentence of the
      -- status.
      --
      is
         Project : constant String := Compiler.binding_Project (the_Plan);
         Name    : constant String := (if Project = "" then "" else ada.Directories.simple_Name (Project));
      begin
         if Project = ""
         then
            return "";

         elsif Compiler.write_Projects (the_Plan, saved_Options.projects_Folder)
         then
            add_Message ("Its project is " & Project & ": a program's project which withs it builds the binding as a library."
                         & ada.Characters.latin_1.LF,
                         Progress => True);
            return " A program's project may 'with' " & Name & ", which builds it.";

         else
            return " " & Name & " is not written, as a file of that name is there which swig4ada-gui did not write.";
         end if;

      exception
         when E : others =>
            return " Its project could not be written: " & ada.Exceptions.exception_Message (E) & ".";
      end project_Note;

   begin
      add_Message (Errors);
      rid_check_Folder;

      if compile_Failed
      then
         select_first_Error (From => First);
      end if;

      if not compile_Failed
      then
         add_Message ("The binding compiles" & (if is_Linked then " and links." else ".") & ada.Characters.latin_1.LF,
                      Progress => True);

         declare
            Note : constant String := project_Note;
         begin
            show_Status (  (if is_Linked then "The binding compiles and links: " else "The binding compiles: ") & Specs & "."
                         & (if is_Linked then "" else " Give its libraries to check that it links too.")
                         & Note
                         & Generated);
         end;

      elsif Count = 0 and Missing = 0
      then
         show_Status ("The binding does not build. See the messages." & Generated);

      elsif Count = 0
      then
         show_Status ("The binding does not link:" & Missing_is & ". Give the library which has them, or ignore them by the messages' menu." & Generated);

      else
         show_Status (  "The binding does not compile:" & Errors_are
                      & (if Missing = 0 then "." else "; and" & Missing_is & ".")
                      & Generated);
      end if;

      set_Running (False);

      if fixing
      then
         fixing_Built := not compile_Failed;
         fix_Soon;     -- Where it builds too, as a warning of swig4ada (865) may have a fix which is sure.
      end if;
   end finish_Compiling;



   function started (From : in Compiler.Step) return Boolean
   --
   -- Starts the first step of compiling the binding, from that one, which has something to do,
   -- and tells whether there is one.
   --
   is
      use Compiler;

      Project : constant String := check_Folder & "/check.gpr";
   begin
      for Each in From .. Step'Last
      loop
         declare
            the_Command : constant String := Command (the_Plan, Each, Project);
         begin
            if         the_Command /= ""
              and then not (Each = link_Wrapper and wrapper_Failed)
            then
               the_Step := Each;
               the_Generator.run (the_Command, in_Folder => check_Folder);
               return True;
            end if;
         end;
      end loop;

      return False;
   end started;



   function on_compile_Tick return Boolean
   --
   -- Gathers what the compilers and the linker put out, and runs each step in turn. The ticks
   -- go on while True is returned.
   --
   is
      use type Compiler.Step;

      Output : unbounded_String;
   begin
      the_Generator.gather (Output);
      append (compile_Output, Output);

      if the_Generator.is_Running
      then
         return True;
      end if;

      if the_Generator.exit_Status /= 0
      then
         compile_Failed := True;
         wrapper_Failed := the_Step = Compiler.compile_Wrapper;
      end if;

      if         the_Step /= Compiler.Step'Last
        and then started (From => Compiler.Step'Succ (the_Step))
      then
         return True;
      end if;

      finish_Compiling;
      warn_Soon;
      find_Soon;
      return False;

   exception
      when E : others =>
         rid_check_Folder;
         set_Running (False);
         fixing := False;
         show_Error ("Unable to compile the binding." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
         return False;
   end on_compile_Tick;



   procedure begin_Steps
   --
   -- Of compiling the binding, by the plan which start_Compiling made.
   --
   is
      Ticker : glib.Main.G_Source_Id;
      pragma Unreferenced (Ticker);

      spec_Count : constant Natural := Natural (the_Plan.Specs.Length);
      body_Count : constant Natural := Natural (the_Plan.Bodies.Length);
      is_Linked  : constant Boolean := not the_Plan.Libraries.is_Empty;
      Specs_are  : constant String  := (if spec_Count = 1 then " 1 spec" else spec_Count'Image & " specs");
      Bodies_are : constant String  := (if body_Count = 1 then " 1 body" else body_Count'Image & " bodies");
   begin
      add_Message (  (if    is_Linked and spec_Count > 0 then "Compiling and linking the wrapper, and compiling" & Specs_are
                                                              & (if body_Count = 0 then "" else " and" & Bodies_are)
                      elsif is_Linked                    then "Compiling and linking the wrapper"
                      elsif spec_Count > 0               then (if body_Count = 0 then "Compiling the wrapper and" & Specs_are
                                                                                 else "Compiling the wrapper," & Specs_are & " and" & Bodies_are)
                      else                                    "Compiling the wrapper")
                   & "." & ada.Characters.latin_1.LF,
                   Progress => True);

      show_Status ("Compiling the binding of '" & short_Name & "' ...");

      if started (From => Compiler.Step'First)     -- As the wrapper is always compiled.
      then
         Ticker := glib.Main.Timeout_Add (Interval => 50,     -- Milliseconds.
                                          Func     => on_compile_Tick'Access);
      end if;
   end begin_Steps;



   procedure end_Generating
   --
   -- Tells of the run of swig4ada which has ended, as generated_Note has it, and goes on with
   -- 'Fix all'.
   --
   is
   begin
      show_Status (to_String (generated_Note));
      set_Running (False);

      if fixing     -- As where an '#error' stopped swig4ada.
      then
         fix_Soon;
      end if;
   end end_Generating;



   function on_print_Tick return Boolean
   --
   -- Gathers what the pretty printers put out, and once they end, tells of a failure and goes on
   -- with compiling the binding, or tells of the run. The ticks go on while True is returned.
   --
   is
      Output : unbounded_String;
   begin
      the_Generator.gather (Output);
      append (print_Output, Output);

      if the_Generator.is_Running
      then
         return True;
      end if;

      if the_Generator.exit_Status /= 0     -- As on a file which a printer can not read, which is left as it was.
      then
         add_Message (  "The pretty printers left some files as they were, and ended with exit status" & the_Generator.exit_Status'Image & ":"
                      & ada.Characters.latin_1.LF
                      & Pretty.Report (to_String (print_Output)));
      end if;

      if print_Compiles
      then   begin_Steps;
      else   end_Generating;
      end if;

      return False;

   exception
      when E : others =>
         rid_check_Folder;
         set_Running (False);
         fixing := False;
         show_Error ("Unable to go on after laying out the binding." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
         return False;
   end on_print_Tick;



   function started_Printing (then_Compile : in Boolean) return Boolean
   --
   -- Starts laying out the specs and bodies which swig4ada has just written, and its wrapper, by
   -- the pretty printers which the system has, and tells whether it did, as the user may not
   -- want them, and there may be none. Once they end, the binding is compiled where
   -- then_Compile, else the run is told of.
   --
   is
      Ticker : glib.Main.G_Source_Id;
      pragma Unreferenced (Ticker);
   begin
      if not print_Check.Get_Active
      then
         return False;
      end if;

      declare
         Filename : constant String           := to_String (run_Filename);
         Options  : constant String           := to_String (run_Options);
         Messages : constant String           := whole_Text (the_Messages);
         Units    :          Filenames.Vector := Compiler.written_Specs (Filename, Options, Messages, Since => run_Start);
         Wrapper  : constant String           := Compiler.wrapper_Name (Filename, Options);
         Shown    : constant String           := (if ada.Directories.exists (Wrapper) then Wrapper else "");

         ada_Program : constant String := Pretty.ada_Printer;
         c_Program   : constant String := Pretty.c_Printer (Compiler.is_CPP (Options));
      begin
         Units.append (Compiler.written_Bodies (Filename, Options, Messages, Since => run_Start));

         declare
            the_Command : constant String := Pretty.Command (Units, Shown, ada_Program, c_Program);
         begin
            if the_Command = ""
            then
               return False;
            end if;

            add_Message (  "Laying out " & Pretty.Printers (Units, Shown, ada_Program, c_Program) & "."
                         & ada.Characters.latin_1.LF,
                         Progress => True);
            show_Status ("Laying out the binding of '" & short_Name & "' ...");

            print_Output   := null_unbounded_String;
            print_Compiles := then_Compile;
            the_Generator.run (the_Command, in_Folder => to_String (run_Folder));
         end;
      end;

      Ticker := glib.Main.Timeout_Add (Interval => 50,     -- Milliseconds.
                                       Func     => on_print_Tick'Access);
      return True;

   exception
      when E : others =>     -- As the printers but lay out what the binding is, it goes on without them.
         add_Message ("The binding could not be laid out: " & ada.Exceptions.exception_Message (E) & ada.Characters.latin_1.LF);
         return False;
   end started_Printing;



   procedure start_Compiling
   --
   -- Of the binding which swig4ada has just written, once its pretty printers have laid it out.
   --
   is
      Folder  : constant String := Compiler.check_Folder;
      Project : constant String := Folder & "/check.gpr";
   begin
      the_Plan := Compiler.to_Plan (Filename  => to_String (run_Filename),
                                    Options   => to_String (run_Options),
                                    Messages  => to_String (run_Output),
                                    Since     => run_Start,
                                    Support   => (if Compiler.crate_Support /= "" then Compiler.crate_Support     -- Under 'alr run', the crate's.
                                                                                 else Compiler.support_Within (saved_Options.support_Folder)),
                                    Libraries => to_String (run_Libraries));
      rid_check_Folder;
      ada.Directories.create_Path (Folder);
      text_File.save (Project, Compiler.project_Text (the_Plan));
      for Each in 1 .. Compiler.check_Count (the_Plan)
      loop
         text_File.save (Folder & "/" & Compiler.check_File (Each), Compiler.check_Text (the_Plan, Each));
      end loop;

      if not the_Plan.Imports.is_Empty
      then
         text_File.save (Folder & "/imports.c", Compiler.imports_Text (the_Plan));
      end if;

      compile_Output := null_unbounded_String;
      compile_Failed := False;
      wrapper_Failed := False;

      if not started_Printing (then_Compile => True)     -- Which begins the steps once it ends, so that they check what is laid out.
      then
         begin_Steps;
      end if;

   exception
      when E : others =>
         rid_check_Folder;
         set_Running (False);
         fixing := False;
         show_Error ("Unable to compile the binding." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end start_Compiling;



   function warnings_Before (Filename : in String) return Message.Tally
   --
   -- Those of the latest run on the interface file which succeeded: of this session, else of
   -- one before, as they are remembered.
   --
   is
   begin
      if run_Tallies.contains (Filename)
      then
         return run_Tallies (Filename);
      end if;

      return saved_Runs.Warnings (Filename);

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error
         | ada.IO_Exceptions.Device_Error =>     -- The cache can not be read, so the run is not compared.
         return Message.no_Tally;
   end warnings_Before;



   function subprograms_Before (Filename : in String) return Bound.Set
   --
   -- Those of the specs of the latest run on the interface file which succeeded, as of
   -- warnings_Before.
   --
   is
   begin
      if run_Bound.contains (Filename)
      then
         return run_Bound (Filename);
      end if;

      return saved_Runs.Subprograms (Filename);

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error
         | ada.IO_Exceptions.Device_Error =>
         return Bound.no_Set;
   end subprograms_Before;



   procedure compare_Run
   --
   -- That which has just ended and succeeded, with the latest before it on the interface file
   -- which succeeded too, ahead of any other message: marks the warnings which are new, and
   -- keeps what to tell of them, and the warnings, for the next session too.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Messages       : constant String             := whole_Text (the_Messages);
      Filename       : constant String             := to_String  (run_Filename);
      the_Comparison : constant Message.Comparison := Message.compared (Messages, Before => warnings_Before (Filename));
      Start          :          Gtk_Text_Iter;
      the_End        :          Gtk_Text_Iter;
      Ignored        :          Boolean;
   begin
      for Each of the_Comparison.Fresh
      loop
         the_Messages.Get_Iter_At_Line (Start, glib.Gint (Each) - 1);
         the_End := Start;

         if not Ends_Line (the_End)
         then
            Forward_To_Line_End (the_End, Ignored);
         end if;

         the_Messages.Apply_Tag (fresh_Tag, Start, the_End);
      end loop;

      run_Tallies.include (Filename, Message.Tally_of (Messages));
      run_Note := to_unbounded_String (Message.Note (the_Comparison));

      begin
         saved_Runs.Warnings_are (run_Tallies (Filename), for_File => Filename);
      exception
         when ada.IO_Exceptions.Name_Error
            | ada.IO_Exceptions.Use_Error
            | ada.IO_Exceptions.Device_Error =>     -- The cache can not be written, so the next session will not compare with this run, though this one still does.
            null;
      end;
   end compare_Run;



   type known_Content is
      record
         Time    : ada.Calendar.Time;            -- When the header had last been written, as it was read,
         is_CPP  : Boolean;                      -- whether it was read for a module of C++,
         Ahead   : Header.Known_Macros;          -- and with which macros defined ahead of it,
         Content : Declaration.Content;          -- and what an '%include' of it binds.
      end record;

   package Content_Maps is new ada.Containers.indefinite_ordered_Maps (String, known_Content);

   known_Contents : Content_Maps.Map;     -- By the absolute names of the headers which a line includes or imports.



   function is_Known (Filename : in String;   is_CPP : in Boolean;
                                              Ahead  : in Header.Known_Macros) return Boolean
   --
   -- Whether what an '%include' of the header of the Filename binds is known, of the header as
   -- it was last written, read with those macros Ahead.
   --
   is
      use type ada.Calendar.Time;
      use type Header.Known_Macros;
   begin
      return         known_Contents.contains (Filename)
             and then known_Contents (Filename).Time   = ada.Directories.Modification_Time (Filename)
             and then known_Contents (Filename).is_CPP = is_CPP
             and then known_Contents (Filename).Ahead  = Ahead;
   end is_Known;



   procedure learn_Content (Filename : in String;   is_CPP : in Boolean;
                                                    Ahead  : in Header.Known_Macros)
   --
   -- Reads the header of the Filename for what an '%include' of it binds (known_Contents),
   -- unless that is known already (is_Known).
   --
   is
   begin
      if not is_Known (Filename, is_CPP, Ahead)
      then
         known_Contents.include (Filename, known_Content' (Time    => ada.Directories.Modification_Time (Filename),
                                                           is_CPP  => is_CPP,
                                                           Ahead   => Ahead,
                                                           Content => Declaration.Contents (text_File.load (Filename), is_CPP, Ahead)));
      end if;
   end learn_Content;



   procedure compare_Binding
   --
   -- The subprograms of the specs which the run that has just ended and succeeded wrote, with
   -- those of the latest run before it on the interface file which succeeded too: lists those
   -- which are lost, after the messages of the run, and keeps what to tell of them, and the
   -- subprograms, for the next session too. Fewer warnings need not mean more is bound, as an
   -- '%ignore' silences a warning by leaving its function out.
   --
   is
      Filename : constant String           := to_String (run_Filename);
      Specs    : constant Filenames.Vector := Compiler.written_Specs (Filename,
                                                                      Options  => to_String (run_Options),
                                                                      Messages => whole_Text (the_Messages),
                                                                      Since    => run_Start);
   begin
      bound_Note := null_unbounded_String;

      if Specs.is_Empty     -- As where the options do not tell where they are written.
      then
         return;
      end if;

      declare
         Now        : constant Bound.Set    := Bound.Subprograms_of (Specs);
         the_Change : constant Bound.Change := Bound.compared (Now, Before => subprograms_Before (Filename));
         Listed     : constant String       := Bound.lost_Messages (the_Change) & Bound.gained_Messages (the_Change);
         the_End    :          gtk.Text_Iter.Gtk_Text_Iter;
      begin
         if Listed /= ""
         then
            the_Messages.Get_End_Iter (the_End);

            if not gtk.Text_Iter.Starts_Line (the_End)     -- The last of a run may have no line end.
            then
               add_Message ([1 => ada.Characters.latin_1.LF]);
            end if;

            declare
               First : constant glib.Gint := the_Messages.Get_Char_Count;
               Start :          gtk.Text_Iter.Gtk_Text_Iter;
            begin
               add_Message (Listed);

               the_Messages.Get_Iter_At_Offset (Start, First);
               the_Messages.Get_End_Iter       (the_End);
               the_Messages.Apply_Tag          (listed_Tag, Start, the_End);
            end;
         end if;

         run_Bound.include (Filename, Now);
         bound_Note := to_unbounded_String (Bound.Note (the_Change));

         begin
            saved_Runs.Subprograms_are (Now, for_File => Filename);
         exception
            when ada.IO_Exceptions.Name_Error
               | ada.IO_Exceptions.Use_Error
               | ada.IO_Exceptions.Device_Error =>     -- As of the warnings.
               null;
         end;
      end;

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error =>     -- A spec has gone since.
         bound_Note := null_unbounded_String;
   end compare_Binding;



   procedure check_Coverage
   --
   -- Lists, after the messages of the run which has just ended and succeeded, the functions,
   -- variables and constants which the headers that the interface file binds itself declare,
   -- as swig4ada sees them, that the binding lacks (Coverage), each at its declaration, with
   -- why, but for those which a directive leaves out, which are counted. The headers are read
   -- as for the tooltip of an '%include', but one larger than 2 MB is passed over, as simdjson.h
   -- (11 MB) takes 2 s to read for its declarations in the debug mode. A function or variable
   -- which a macro renames is looked for by the name which swig4ada sees (the_Renaming), and so
   -- is the name of a directive after the macro, as swig4ada expands that too.
   --
   is
      use ada.Characters.latin_1;
      use type ada.Directories.File_Size;

      largest_Header : constant := 2_000_000;     -- In bytes.

      Filename : constant String           := to_String (run_Filename);
      Options  : constant String           := to_String (run_Options);
      Text     : constant String           := text_File.load (Filename);     -- As the run read it.
      Folder   : constant String           := ada.Directories.containing_Directory (Filename);
      is_CPP   : constant Boolean          := Compiler.is_CPP (Options);
      Specs    : constant Filenames.Vector := Compiler.written_Specs (Filename,
                                                                      Options  => Options,
                                                                      Messages => whole_Text (the_Messages),
                                                                      Since    => run_Start);
      Wrapper  : constant String           := Compiler.wrapper_Name (Filename, Options);
      Dirs     :          Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Texts    :          Filenames.Vector;
      Unbounds :          Coverage.Unbound_Vectors.Vector;
      Checked  :          Natural := 0;


      function Shown (Header : in String) return String
      --
      -- The name of the Header as a message gives it: from the folder of the interface file,
      -- where it is within that, else in full.
      --
      is (if         Header'Length > Folder'Length + 1
            and then Header (Header'First .. Header'First + Folder'Length) = Folder & "/"
          then Header (Header'First + Folder'Length + 1 .. Header'Last)
          else Header);


      function Told_about (Header : in String) return Coverage.told_Vectors.Vector
      --
      -- The messages of the run about the Header.
      --
      is
         Result : Coverage.told_Vectors.Vector;
      begin
         for Each of file_Warnings (Header,   last_Line => 0)
         loop
            Result.append (Coverage.Told' (Line => Each.Line,
                                           Text => Each.Text));
         end loop;

         return Result;
      end Told_about;

   begin
      unbound_Note := null_unbounded_String;

      if not Filenames.is_Readable (Wrapper)
      then
         return;
      end if;

      for Each of Specs
      loop
         Texts.append (text_File.load (Each));
      end loop;

      learn_Renaming (Text, Folder, Options);

      for Each of Dirs
      loop
         declare
            Name    : constant String := to_String (Each.Name);
            Seen_as : constant String := last_Renamed (Name, the_Renaming.Seen);
         begin
            if Seen_as /= ""
            then
               declare
                  Ahead : constant Header.Known_Macros := Macros_ahead (Text, Each.Line, Folder, Options, swig_Library_Folder);
               begin
                  if        not Ahead.is_Whole
                    or else Ahead.Names.contains (last_Part (Name))     -- So swig4ada expands it in the directive too.
                  then
                     Each.Name := to_unbounded_String (Seen_as);
                  end if;
               end;
            end if;
         end;
      end loop;

      declare
         the_Binding : constant Coverage.Binding := Coverage.to_Binding (text_File.load (Wrapper), Texts);
      begin
         for Each of Module.own_Headers (Filename, Options, Text)
         loop
            if ada.Directories.Size (Each) <= largest_Header
            then
               declare
                  Found : Boolean;
                  Ahead : Header.Known_Macros;
               begin
                  Macros_before (Text, Each, Folder, Options, swig_Library_Folder, Found, Ahead);
                  learn_Content (Each, is_CPP, Ahead);
                  know          (Each);

                  declare
                     Content  : constant Declaration.Content    := known_Contents (Each).Content;
                     Source   : constant String                 := to_String (known_Headers (Each).Text);
                     the_Uses : constant Declaration.Use_Vector := known_Headers (Each).the_Uses;
                     Doubtful : constant Header.Unseen_Lines    := Header.doubtful_Parts (Source, is_CPP, Ahead);
                     Lacked   : constant Coverage.Unbound_Vectors.Vector
                       := Coverage.Unbound_in (Shown (Each), Source, Content, the_Uses, Doubtful,
                                               Messages    => [],     -- As those of the run are read only where it lacks something.
                                               Directives  => Dirs,
                                               Renamings   => the_Renaming.Seen,
                                               the_Binding => the_Binding);
                  begin
                     Checked := Checked + Coverage.checked_Count (Content);

                     if not Lacked.is_Empty
                     then
                        Unbounds.append (Coverage.Unbound_in (Shown (Each), Source, Content, the_Uses, Doubtful,
                                                              Messages    => Told_about (Each),
                                                              Directives  => Dirs,
                                                              Renamings   => the_Renaming.Seen,
                                                              the_Binding => the_Binding));
                     end if;
                  end;
               end;
            end if;
         end loop;
      end;

      unbound_Note := to_unbounded_String (Coverage.Note (Unbounds, Checked));

      declare
         Told    : constant String := Coverage.Report (Unbounds, Checked);
         the_End :          gtk.Text_Iter.Gtk_Text_Iter;
      begin
         if Told = ""
         then
            return;
         end if;

         the_Messages.Get_End_Iter (the_End);

         if not gtk.Text_Iter.Starts_Line (the_End)     -- The last of a run may have no line end.
         then
            add_Message ([1 => LF]);
         end if;

         declare
            First : constant glib.Gint := the_Messages.Get_Char_Count;
            Start :          gtk.Text_Iter.Gtk_Text_Iter;
         begin
            add_Message (Told);

            the_Messages.Get_Iter_At_Offset (Start, First);
            the_Messages.Get_End_Iter       (the_End);
            the_Messages.Apply_Tag          (listed_Tag, Start, the_End);     -- Which F8 passes over, as it does the subprograms lost.
         end;
      end;

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error =>     -- A spec, a header, the wrapper or the interface file has gone since.
         unbound_Note := null_unbounded_String;
   end check_Coverage;



   function on_Tick return Boolean
   --
   -- Shows what swig4ada has put out since the last tick, a whole line at a time so as
   -- not to divide a character. The ticks go on while True is returned.
   --
   is
      use ada.Characters.latin_1;

      Output    : unbounded_String;
      last_Line : Natural;
      Missing   : Natural := 0;
   begin
      the_Generator.gather (Output);

      append (run_Output, Output);
      append (part_Line,  Output);
      last_Line := Index (part_Line, [1 => LF], Going => ada.Strings.Backward);

      if not the_Generator.is_Running
      then
         last_Line := Length (part_Line);
      end if;

      if last_Line > 0
      then
         add_Message (Slice (part_Line, 1, last_Line));
         Delete (part_Line, 1, last_Line);
      end if;

      if the_Generator.is_Running
      then
         return True;
      end if;

      warn_Soon;
      find_Soon;

      if the_Generator.exit_Status = 0
      then
         compare_Run;         -- Ahead of the check, whose messages are not of the run,
         compare_Binding;     -- and of the subprograms which are lost,
         check_Coverage;      -- and of what the headers declare that the binding lacks.
      end if;

      if the_Generator.exit_Status = 0     -- As swig4ada says nothing of a directive whose name matches nothing.
      then
         check_Names (Before => "", Done => "", Quiet => True, Missing => Missing);
      end if;

      if         the_Generator.exit_Status = 0
        and then compile_After
      then
         compile_After := False;
         start_Compiling;
         return False;
      end if;

      compile_After := False;

      if the_Generator.exit_Status = 0
      then   generated_Note := to_unbounded_String (  "The binding has been generated, with " & to_String (run_Note) & "." & bound_Status
                                                    & (if    Missing = 1 then " 1 name of its directives is declared in no header."
                                                       elsif Missing > 1 then Missing'Image & " names of its directives are declared in no header."
                                                       else                   "")
                                                    & (if         ada.Strings.fixed.Index (whole_Text (the_Messages), ": Warning ") = 0
                                                         and then Missing = 0
                                                       then   ""
                                                       else   " Right click a warning for what may be done about it. F8 goes to the next."));
      else   generated_Note := to_unbounded_String ("swig4ada failed, with exit status" & the_Generator.exit_Status'Image & ".");
      end if;

      if         the_Generator.exit_Status = 0
        and then started_Printing (then_Compile => False)     -- Which tells of the run once it ends.
      then
         return False;
      end if;

      end_Generating;
      return False;
   end on_Tick;



   procedure generate
   is
      Saved  : Boolean := True;
      Ticker : glib.Main.G_Source_Id;
      pragma Unreferenced (Ticker);
   begin
      check_Disk (Asking => True);     -- So that the text which is run on is that which is shown.

      if        the_Filename = ""
        or else the_Text.Get_Modified
      then
         save (Saved);
      end if;

      if not Saved
      then
         return;
      end if;

      part_Line     := null_unbounded_String;
      run_Folder    := to_unbounded_String (ada.Directories.containing_Directory (to_String (the_Filename)));
      run_Filename  := the_Filename;
      run_Options   := to_unbounded_String (options_Entry  .Get_Text);
      run_Libraries := to_unbounded_String (libraries_Entry.Get_Text);
      run_Start     := ada.Calendar.Clock;
      run_Output    := null_unbounded_String;
      run_Note      := null_unbounded_String;
      bound_Note    := null_unbounded_String;
      unbound_Note  := null_unbounded_String;
      has_Context   := False;

      the_Messages.Set_Text ("");
      remember_Options;

      the_Generator.start (Filename => to_String (the_Filename),
                           Options  => options_Entry.Get_Text);

      set_Running (True);
      show_Status ("Generating the binding of '" & short_Name & "' ...");

      Ticker := glib.Main.Timeout_Add (Interval => 50,     -- Milliseconds.
                                       Func     => on_Tick'Access);
   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end generate;



   function support_Known return Boolean
   --
   -- Asks where the support packages are, unless Alire provides the crate of them (under 'alr
   -- run'), or a folder is remembered which has them, or holds them as swig4ada's sources and
   -- its crate do (Compiler.support_Within): a root of swig4ada's sources remembered from before
   -- its a903b84a has them in 'swig4ada_support/source' alone.
   --
   is
      use ada.Directories;

      Remembered : constant String := saved_Options.support_Folder;
   begin
      if        Compiler.crate_Support /= ""
        or else Compiler.support_Within (Remembered) /= ""
      then
         return True;
      end if;

      declare
         Folder : constant String := chosen_Folder ("Choose the folder of swig4ada's support packages ('swig.ads', 'swig-pointers.ads' and the others), "
                                                    & "or the root of swig4ada's sources, which has them in 'swig4ada_support/source'",
                                                    From => (if the_Filename = "" then current_Directory
                                                                                  else containing_Directory (to_String (the_Filename))));
      begin
         if Folder = ""
         then
            return False;
         end if;

         if Compiler.support_Within (Folder) = ""
         then
            show_Error ("There is no 'swig.ads' in '" & Folder & "', nor in its 'swig4ada_support/source' or 'source'. The support packages come "
                        & "with swig4ada's sources, in their folder 'swig4ada_support/source', and in the crate 'swig4ada_support' of Alire.");
            return False;
         end if;

         saved_Options.support_Folder_is (Compiler.support_Within (Folder));
         return True;
      end;
   end support_Known;



   procedure compile
   --
   -- Generates the binding, and then compiles it.
   --
   is
   begin
      if not support_Known
      then
         return;
      end if;

      compile_After := True;
      generate;

      if not the_Generator.is_Running     -- As when it was not saved.
      then
         compile_After := False;
      end if;

   exception
      when E : others =>
         compile_After := False;
         show_Error (ada.Exceptions.exception_Message (E));
   end compile;



   ------------
   --- Handlers
   --

   procedure on_New (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      if may_discard_Edits
      then
         Document_is (Filename => "", Text => "");
         show_Status ("Started an interface file.");
      end if;
   end on_New;



   procedure on_Draft (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      if may_discard_Edits
      then
         declare
            Headers : constant Filenames.Vector := chosen_Headers;
         begin
            if chosen_Package /= ""
            then
               draft_Package (to_String (chosen_Package));

            elsif not Headers.is_Empty
            then
               draft_from (Headers);
            end if;
         end;
      end if;

   exception
      when E : others =>
         show_Error ("Unable to draft an interface file." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_Draft;



   procedure on_Open (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      if may_discard_Edits
      then
         declare
            Filename : constant String := chosen_File ("Open an interface file", "Open", gtk.File_Chooser.Action_Open);
         begin
            if Filename /= ""
            then
               load (Filename);
            end if;
         end;
      end if;
   end on_Open;



   procedure on_Save (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);

      Ignored : Boolean;
   begin
      save (Saved => Ignored);
   end on_Save;



   procedure on_save_As (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);

      Ignored : Boolean;
   begin
      save_as (Saved => Ignored);
   end on_save_As;



   procedure on_Undo (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      undo;
   end on_Undo;



   procedure on_Redo (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      redo;
   end on_Redo;



   procedure on_Generate (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      fixing        := False;     -- The user's run ends 'Fix all'.
      compile_After := False;
      generate;
   end on_Generate;



   procedure on_Compile (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      fixing := False;
      compile;
   end on_Compile;



   procedure on_Modified_changed (Self : access Gtk_Text_Buffer_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      show_Title;
   end on_Modified_changed;



   --------------
   --- Completion
   --

   completion_Popover : gtk.Popover.Gtk_Popover;           -- At the editor's cursor, while it is shown,
   completion_Store   : gtk.List_Store.Gtk_List_Store;     -- with the names which may be what has been typed of one,
   completion_List    : gtk.Tree_View.Gtk_Tree_View;       -- in a list.
   completion_Start   : Natural := 0;                      -- Where what has been typed begins, by offset.
   completion_Names   : Header.Name_Set;                   -- Those which the headers declare or define,
   completion_Headers : unbounded_String;                  -- for these, each with when it was written,
   completion_Pending : Boolean := False;                  -- and whether the list is to be made again once Gtk is idle.

   most_Completions : constant := 500;



   function completion_Shown return Boolean
   is
      use type gtk.Popover.Gtk_Popover;
   begin
      return completion_Popover /= null and then completion_Popover.Get_Visible;
   end completion_Shown;



   procedure hide_Completion
   is
   begin
      if completion_Shown
      then
         completion_Popover.Hide;
      end if;
   end hide_Completion;



   function know_Names return Boolean
   --
   -- Gathers the names which the headers that the interface file binds or imports declare or
   -- define (Declaration.declared_Names), unless they are known already and no header has been
   -- written since. False where there are no headers.
   --
   is
      Headers : constant Filenames.Vector := bound_Headers;
      Signed  :          unbounded_String;
   begin
      if Headers.is_Empty
      then
         return False;
      end if;

      for Each of Headers
      loop
         know (Each);
         append (Signed, Each & " " & ada.Calendar.Formatting.Image (known_Headers (Each).Time, Include_Time_Fraction => True) & ada.Characters.latin_1.LF);
      end loop;

      if Signed /= completion_Headers
      then
         completion_Names.clear;

         for Each of Headers
         loop
            completion_Names.union (Declaration.declared_Names (known_Headers (Each).the_Uses,
                                                                Plain => to_String (known_Headers (Each).Plain)));
         end loop;

         completion_Headers := Signed;
      end if;

      return True;
   end know_Names;



   function typed_Name return String
   --
   -- What has been typed of a name at the editor's cursor (Directive.name_Start), which may be
   -- nothing. It is of ASCII, as a name is, so its length is that in characters too.
   --
   is
      use gtk.Text_Iter;

      Cursor     : Gtk_Text_Iter;
      line_Start : Gtk_Text_Iter;
   begin
      the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);
      line_Start := Cursor;
      Set_Line_Offset (line_Start, 0);

      declare
         Line : constant String := the_Text.Get_Text (line_Start, Cursor, Include_Hidden_Chars => True);
      begin
         return Line (Directive.name_Start (Line, Line'Last + 1) .. Line'Last);
      end;
   end typed_Name;



   function cursor_Offset return Natural
   is
      Cursor : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);
      return Natural (gtk.Text_Iter.Get_Offset (Cursor));
   end cursor_Offset;



   procedure select_Completion (Row : in gtk.Tree_Model.Gtk_Tree_Iter)
   --
   -- Of the list, which is scrolled to it.
   --
   is
      Path : constant gtk.Tree_Model.Gtk_Tree_Path := completion_Store.Get_Path (Row);
   begin
      completion_List.Get_Selection.Select_Iter (Row);
      completion_List.Scroll_To_Cell (Path, null, Use_Align => False,
                                                  Row_Align => 0.0,
                                                  Col_Align => 0.0);
      gtk.Tree_Model.Path_Free (Path);
   end select_Completion;



   procedure fill_Completion
   --
   -- With the names which may be what has been typed of one at the editor's cursor
   -- (Directive.Completions), the first selected, and points the list at it; or hides the list
   -- where the cursor is no longer at the end of what was typed, or no name may be it.
   --
   is
      use gtk.Text_Iter;

      Typed  : constant String := typed_Name;
      Start  :          Gtk_Text_Iter;
      Here   :          gdk.Rectangle.Gdk_Rectangle;
      X, Y   :          glib.Gint;
      Row    :          gtk.Tree_Model.Gtk_Tree_Iter;
      Least  :          glib.Gint;
      Wanted :          glib.Gint;
   begin
      if cursor_Offset - Typed'Length /= completion_Start     -- As a blank was typed, or the cursor was put elsewhere.
      then
         hide_Completion;
         return;
      end if;

      declare
         Found : constant Filenames.Vector := Directive.Completions (Typed, completion_Names, Most => most_Completions);
      begin
         if Found.is_Empty
         then
            hide_Completion;
            show_Status ("No name which the headers declare or define may be '" & Typed & "'.");
            return;
         end if;

         completion_Store.Clear;

         for Each of Found
         loop
            completion_Store.Append (Row);
            completion_Store.Set    (Row, 0, Each);
         end loop;

         completion_List.Get_Preferred_Width (Least, Wanted);     -- Gtk gives rows their height as it asks for this, not for that, so that else the
         completion_Popover.Queue_Resize;                         -- list would be made as high as but the rows which it had known.
         select_Completion (completion_Store.Get_Iter_First);

         show_Status (  (if Natural (Found.Length) = most_Completions then "The first" else "")
                      & Found.Length'Image & " names of the headers may be "
                      & (if Typed = "" then "put in" else "'" & Typed & "'")
                      & ". Return or Tab puts in that chosen, Escape closes the list.");
      end;

      the_Text.Get_Iter_At_Offset (Start, glib.Gint (completion_Start));
      text_View.Get_Iter_Location (Start, Here);
      text_View.Buffer_To_Window_Coords (gtk.Enums.Text_Window_Widget, Here.X, Here.Y, X, Y);
      completion_Popover.Set_Pointing_To ((X => X, Y => Y, Width => 1, Height => Here.Height));

      if not completion_Popover.Get_Visible
      then
         completion_Popover.Show;
      end if;
   end fill_Completion;



   function on_complete_Idle (Unused : in Boolean) return Boolean
   is
   begin
      completion_Pending := False;

      if completion_Shown
      then
         fill_Completion;
      end if;

      return False;

   exception
      when E : others =>
         hide_Completion;
         show_Status ("Unable to list the names: " & ada.Exceptions.exception_Message (E));
         return False;
   end on_complete_Idle;



   procedure complete_Soon
   --
   -- Lists again the names which may be what has been typed, while the list is shown, as the
   -- text changes, the cursor moves or the editor is scrolled, once Gtk has done with these.
   --
   is
      Completing : glib.Main.G_Source_Id;
      pragma Unreferenced (Completing);
   begin
      if         completion_Shown
        and then not completion_Pending
      then
         completion_Pending := True;
         Completing         := Idle_Sources.Idle_Add (on_complete_Idle'Access,
                                                      Data     => True,
                                                      Priority => glib.Main.Priority_High_Idle);     -- Ahead of Gtk's drawing.
      end if;
   end complete_Soon;



   procedure accept_Completion
   --
   -- Puts the name chosen in the list in place of what has been typed of it, as one edit.
   --
   is
      use gtk.Text_Iter,
          gtk.Tree_Model;

      Model  : Gtk_Tree_Model;
      Row    : Gtk_Tree_Iter;
      Start  : Gtk_Text_Iter;
      Cursor : Gtk_Text_Iter;
   begin
      completion_List.Get_Selection.Get_Selected (Model, Row);

      if Row = Null_Iter
      then
         return;
      end if;

      declare
         Name : constant String := Get_String (Model, Row, 0);
      begin
         hide_Completion;

         the_Text.Begin_User_Action;
         the_Text.Get_Iter_At_Mark   (Cursor, the_Text.Get_Insert);
         the_Text.Get_Iter_At_Offset (Start,  glib.Gint (completion_Start));
         the_Text.Delete (Start, Cursor);
         the_Text.Insert (Start, Name);
         the_Text.End_User_Action;

         text_View.Scroll_Mark_Onscreen (the_Text.Get_Insert);
         text_View.Grab_Focus;     -- From the list, where it was clicked.
         show_Status ("Put in " & Name & ".");
      end;
   end accept_Completion;



   procedure move_Completion (Up : in Boolean;   Rows : in Positive := 1)
   --
   -- The selection of the list, by as many Rows as there are, short of the first or the last.
   --
   is
      use gtk.Tree_Model;

      Model : Gtk_Tree_Model;
      Row   : Gtk_Tree_Iter;
      Next  : Gtk_Tree_Iter;
   begin
      completion_List.Get_Selection.Get_Selected (Model, Row);

      if Row = Null_Iter
      then
         return;
      end if;

      for Each in 1 .. Rows
      loop
         Next := Row;

         if Up
         then   Previous (Model, Next);
         else   gtk.Tree_Model.Next (Model, Next);
         end if;

         exit when Next = Null_Iter;
         Row := Next;
      end loop;

      select_Completion (Row);
   end move_Completion;



   procedure on_completion_Row (Self   : access gtk.Tree_View.Gtk_Tree_View_Record'Class;
                                Path   : gtk.Tree_Model.Gtk_Tree_Path;
                                Column : not null access gtk.Tree_View_Column.Gtk_Tree_View_Column_Record'Class)
   --
   -- Of a click on a name.
   --
   is
      pragma Unreferenced (Self, Column);
      Row : constant gtk.Tree_Model.Gtk_Tree_Iter := completion_Store.Get_Iter (Path);
   begin
      select_Completion (Row);
      accept_Completion;

   exception
      when E : others =>
         show_Error ("Unable to put in the name." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_completion_Row;



   procedure make_Completion
   --
   -- The list, which the editor keeps the keys from, so that what is typed goes on into the text.
   --
   is
      Scroller      : gtk.Scrolled_Window.Gtk_Scrolled_Window;
      Column        : gtk.Tree_View_Column.Gtk_Tree_View_Column;
      Render        : gtk.Cell_Renderer_Text.Gtk_Cell_Renderer_Text;
      Ignored_Count : glib.Gint;
   begin
      gtk.List_Store.Gtk_New (completion_Store, [glib.GType_String]);
      gtk.Tree_View.Gtk_New  (completion_List, gtk.List_Store."+" (completion_Store));
      completion_List.Set_Headers_Visible          (False);
      completion_List.Set_Enable_Search            (False);
      completion_List.Set_Can_Focus                (False);
      completion_List.Set_Activate_On_Single_Click (True);
      completion_List.On_Row_Activated             (on_completion_Row'Access);

      gtk.Tree_View_Column.Gtk_New   (Column);
      gtk.Cell_Renderer_Text.Gtk_New (Render);
      glib.Properties.Set_Property (Render, gtk.Cell_Renderer_Text.Family_Property, "Monospace");     -- As the editor's.
      Column.Pack_Start    (Render, Expand => True);
      Column.Add_Attribute (Render, "text", 0);
      Ignored_Count := completion_List.Append_Column (Column);

      gtk.Scrolled_Window.Gtk_New (Scroller);
      Scroller.Set_Policy                  (gtk.Enums.Policy_Never, gtk.Enums.Policy_Automatic);
      Scroller.Set_Propagate_Natural_Width  (True);
      Scroller.Set_Propagate_Natural_Height (True);
      Scroller.Set_Max_Content_Height       (300);
      Scroller.Add (completion_List);
      Scroller.Show_All;

      gtk.Popover.Gtk_New (completion_Popover, Relative_To => text_View);
      completion_Popover.Set_Modal    (False);     -- So that the editor keeps the focus.
      completion_Popover.Set_Position (gtk.Enums.Pos_Bottom);
      completion_Popover.Add (Scroller);
   end make_Completion;



   procedure show_Completion
   --
   -- Of Ctrl+Space: lists, at the editor's cursor, the names which the headers that the interface
   -- file binds or imports declare or define, which may be what has been typed of one there,
   -- for that chosen to be put in its place. The list keeps up with what is typed after.
   --
   is
      use type gtk.Popover.Gtk_Popover;
   begin
      if not know_Names
      then
         show_Status ("The interface file binds no header, so there are no names to offer.");
         return;
      end if;

      if completion_Popover = null
      then
         make_Completion;
      end if;

      completion_Start := cursor_Offset - typed_Name'Length;
      fill_Completion;
   end show_Completion;



   -------------
   --- Name tips
   --

   tip_Key  : unbounded_String;     -- The name which the editor's tooltip told of last, and its line,
   tip_Text : unbounded_String;     -- and what it told, as markup, or "" for nothing, until the text changes.

   most_Unread_for_Tip : constant := 2_000_000;     -- Bytes of headers which a tooltip reads, at most, as 0.4 s in the debug mode.



   function unread_Size (Headers : in Filenames.Vector) return ada.Directories.File_Size
   --
   -- That of those of the Headers which have not been read, or have been written since.
   --
   is
      use type ada.Calendar.Time,
               ada.Directories.File_Size;

      Size : ada.Directories.File_Size := 0;
   begin
      for Each of Headers
      loop
         if        not known_Headers.contains (Each)
           or else known_Headers (Each).Time /= ada.Directories.Modification_Time (Each)
         then
            Size := Size + ada.Directories.Size (Each);
         end if;
      end loop;

      return Size;
   end unread_Size;



   function name_Tip (Name : in     String;   Line : in String;
                      Read :    out Boolean) return String
   --
   -- What the editor's tooltip tells of the Name, which the Line has, as markup: where the
   -- headers which the interface file binds or imports declare it (as the editor's menu finds
   -- it), with the lines of the declaration, or define it as a macro, or name it; else, where
   -- a directive on the Line acts on it, that none does. "" for nothing, as where there are no
   -- headers, or where those not read yet are too large to read as the pointer goes over a name:
   -- they are not Read, so the tip may be other once something else has read them.
   --
   is
      use type ada.Directories.File_Size;

      Headers : constant Filenames.Vector := bound_Headers;


      function code (Text : in String) return String
      is ("<tt>" & glib.Convert.Escape_Text (Text) & "</tt>");

   begin
      Read := Headers.is_Empty or else unread_Size (Headers) <= most_Unread_for_Tip;

      if        Headers.is_Empty
        or else not Read
      then
         return "";
      end if;

      declare
         the_Site : constant Site := declaration_Site (Name, Headers);
      begin
         if the_Site.Line = 0
         then
            for Each of Directive.Names_in (Line)
            loop
               if Each.Name = Name
               then
                  return glib.Convert.Escape_Text (Name & " is declared in no header which this file binds, nor is it a macro of one, "
                                                        & "so the directive does nothing.");
               end if;
            end loop;

            return "";
         end if;

         declare
            Filename : constant String  := to_String (the_Site.Filename);
            the_Uses : Declaration.Use_Vector renames known_Headers (Filename).the_Uses;
            Text     : constant String  := to_String (known_Headers (Filename).Text);
            Place    : constant String  := ada.Directories.simple_Name (Filename) & ", line" & the_Site.Line'Image;
         begin
            case the_Site.Kind
            is
               when Declared =>
                  declare
                     Others_Count : constant Integer := Integer (Declaration.declaring_Lines (to_String (the_Site.Looked_up), the_Uses).Length) - 1;     -- As of overloads.
                  begin
                     return glib.Convert.Escape_Text (  to_String (the_Site.Found) & " is declared in " & Place
                                                      & (if Others_Count > 0 then " (and" & Others_Count'Image & " more)" else "")
                                                      & (if the_Site.Looked_up = Name then "" else ", and a macro renames it to " & Name) & ":")
                            & ada.Characters.latin_1.LF & code (Declaration.declaration_Text (Text, the_Site.Line));
                  end;

               when Defined =>
                  return glib.Convert.Escape_Text (Name & " is a macro of " & Place & ":")
                         & ada.Characters.latin_1.LF & code (Declaration.declaration_Text (Text, the_Site.Line, Most => 1));

               when Named =>
                  return glib.Convert.Escape_Text ("No header is seen to declare " & Name & ", but a macro may, as on " & Place & ":")
                         & ada.Characters.latin_1.LF & code (Declaration.declaration_Text (Text, the_Site.Line, Most => 1));
            end case;
         end;
      end;
   end name_Tip;



   function inclusion_Tip (Line : in String;   Number : in Positive) return String
   --
   -- What an '%include' of the header which the Line, of that Number in the editor's text,
   -- includes or imports binds, which an '%import' does not (Declaration.Contents), with some
   -- of the names of each kind, as the macros defined ahead of the line leave it to swig4ada
   -- (Macros_ahead). "" where the Line is of neither (Module.Switched), or the header is not
   -- found, or is not known yet and is too large to read as the pointer goes over the line.
   --
   is
      use type ada.Directories.File_Size;

      is_Include : constant Boolean := Module.Name_in (Line, "%include") /= "";
      Name       : constant String  := Module.Name_in (Line, (if is_Include then "%include" else "%import"));
   begin
      if Module.Switched (Line) = ""
      then
         return "";
      end if;

      declare
         Options : constant String  := options_Entry.Get_Text;
         Folder  : constant String  := (if the_Filename = "" then ada.Directories.current_Directory
                                                            else ada.Directories.containing_Directory (to_String (the_Filename)));
         Found   : constant String  := Module.included_File (Name, Folder  => Folder,
                                                                   Options => Options,
                                                                   Library => swig_Library_Folder);
         is_CPP  : constant Boolean := Compiler.is_CPP (Options);
      begin
         if Found = ""
         then
            return "";
         end if;

         declare
            Ahead : constant Header.Known_Macros := Macros_ahead (whole_Text (the_Text), Number, Folder, Options, swig_Library_Folder);
         begin
            if not is_Known (Found, is_CPP, Ahead)
            then
               if ada.Directories.Size (Found) > most_Unread_for_Tip
               then
                  return "";
               end if;

               learn_Content (Found, is_CPP, Ahead);
            end if;
         end;

         declare
            use Declaration;

            the_Content : constant Content := known_Contents (Found).Content;
            Bound       : constant String  := Summary (the_Content, most_Names => 6);
            None        : constant String  := "no function, variable or constant";
         begin
            if Bound = ""
            then
               return (if is_Include then "This %include binds nothing which an %import would not: " & Name & " declares " & None & "."
                                     else "An %include of " & Name & " would bind nothing more than this %import: it declares " & None & ".");
            end if;

            return (if is_Include then "This %include binds " & Bound & ", which an %import would not."
                                  else "An %include of " & Name & " would bind " & Bound & ", which this %import does not.");
         end;
      end;
   end inclusion_Tip;



   complete_Place : Integer := -1;     -- Where in the text the editor's menu was asked for, or -1 when that is at its cursor.



   procedure on_complete_Item (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Of the editor's menu: lists the names for the place where it was asked for, as Ctrl+Space
   -- would for the cursor, which is put there.
   --
   is
      pragma Unreferenced (Self);

      Site : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if complete_Place >= 0
      then
         the_Text.Get_Iter_At_Offset (Site, glib.Gint (complete_Place));
         the_Text.Place_Cursor (Site);
      end if;

      show_Completion;

   exception
      when E : others =>
         show_Error ("Unable to list the names." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_complete_Item;



   function on_text_Focus_out (Self  : access Gtk_Widget_Record'Class;
                               Event : in     gdk.Event.Gdk_Event_Focus) return Boolean
   --
   -- Hides the list of names, as what is typed no longer goes to the editor.
   --
   is
      pragma Unreferenced (Self, Event);
   begin
      hide_Completion;
      return False;
   end on_text_Focus_out;



   procedure on_Text_changed (Self : access Gtk_Text_Buffer_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      show_Cursor;
      show_History;
      fit_Numbers (text_View);
      place_at_Selection;
      colour_Soon;
      mark_Soon;
      note_Soon;
      same_Soon;
      complete_Soon;
      acted_Key := null_unbounded_String;     -- So that F12 finds the places anew,
      tip_Key   := null_unbounded_String;     -- and a tooltip, the declaration of a name.
   end on_Text_changed;



   procedure on_Messages_changed (Self : access Gtk_Text_Buffer_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      warn_Soon;
      find_Soon;
   end on_Messages_changed;



   procedure on_Style_updated (Self : access Gtk_Widget_Record'Class)
   --
   -- As where the theme is changed, from a light one to a dark.
   --
   is
      pragma Unreferenced (Self);
   begin
      set_Colours;
   end on_Style_updated;



   procedure on_begin_Action (Self : access Gtk_Text_Buffer_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      the_History.begin_Step;
   end on_begin_Action;



   procedure on_end_Action (Self : access Gtk_Text_Buffer_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      the_History.end_Step;
   end on_end_Action;



   procedure on_Insert (Self     : access Gtk_Text_Buffer_Record'Class;
                        Location : in     gtk.Text_Iter.Gtk_Text_Iter;
                        Text     : in     glib.UTF8_String;
                        Length   : in     glib.Gint)
   --
   -- Called before the text is inserted. The Length is in bytes, and any of the Text beyond
   -- it is not inserted.
   --
   is
      pragma Unreferenced (Self);
   begin
      if Recording
      then
         the_History.add ((Kind   => History.Insertion,
                           Offset => Natural (gtk.Text_Iter.Get_Offset (Location)),
                           Text   => to_unbounded_String (Text (Text'First .. Text'First + Natural (Length) - 1))));
      end if;
   end on_Insert;



   procedure on_Delete_range (Self    : access Gtk_Text_Buffer_Record'Class;
                              Start   : in     gtk.Text_Iter.Gtk_Text_Iter;
                              the_End : in     gtk.Text_Iter.Gtk_Text_Iter)
   --
   -- Called before the text is deleted.
   --
   is
      pragma Unreferenced (Self);
   begin
      if Recording
      then
         the_History.add ((Kind   => History.Deletion,
                           Offset => Natural (gtk.Text_Iter.Get_Offset (Start)),
                           Text   => to_unbounded_String (the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True))));
      end if;
   end on_Delete_range;



   procedure on_Mark_set (Self     : access Gtk_Text_Buffer_Record'Class;
                          Location : in     gtk.Text_Iter.Gtk_Text_Iter;
                          Mark     : not null access gtk.Text_Mark.Gtk_Text_Mark_Record'Class)
   --
   -- Of the text, the source or the messages.
   --
   is
      pragma Unreferenced (Location);

      Name : constant String := gtk.Text_Mark.Get_Name (Mark);
   begin
      if Gtk_Text_Buffer (Self) = the_Text
      then
         show_Cursor;

         if Name = "insert"
         then
            note_Soon;
            brackets_Soon;
            complete_Soon;
         end if;

         if Name in "insert" | "selection_bound"
         then
            same_Soon;
         end if;
      end if;

      if         Gtk_Text_Buffer (Self) = the_Source
        and then Name = "insert"
      then
         brackets_Soon;
      end if;

      if         Gtk_Text_Buffer (Self) = searched_Text
        and then searched_View.Has_Focus     -- As the user moves the cursor, or selects,
        and then (Name = "insert" or Name = "selection_bound")     -- and not as Gtk sets a mark of its own, as for scrolling.
      then
         place_at_Selection;

         if find_Bar.Get_Visible
         then
            show_Found;
         end if;
      end if;
   end on_Mark_set;



   function message_Offset (Event : in gdk.Event.Gdk_Event_Button) return Integer
   --
   -- That of the character of the messages which is under the pointer, or -1 where the pointer
   -- is beside their text.
   --
   is
      use gtk.Enums;

      X, Y : glib.Gint;
      Site : aliased gtk.Text_Iter.Gtk_Text_Iter;
   begin
      messages_View.Window_To_Buffer_Coords (Text_Window_Text, glib.Gint (Event.X),
                                                               glib.Gint (Event.Y), X, Y);

      if messages_View.Get_Iter_At_Location (Site'Access, X, Y)
      then   return Integer (gtk.Text_Iter.Get_Offset (Site));
      else   return -1;
      end if;
   end message_Offset;



   function created_Spec (Line : in String) return String
   --
   -- The full name of the spec which the Line of the messages tells of creating, in the latest
   -- run, else "".
   --
   is
      Name : constant String := Compiler.created_Spec (Line);
   begin
      if        Name = ""
        or else run_Filename = ""
      then
         return "";
      end if;

      return Compiler.specs_Folder (to_String (run_Filename), to_String (run_Options)) & "/" & Name;
   end created_Spec;



   procedure show_Spec (Filename : in String)
   --
   -- Which a run wrote, beside the editor.
   --
   is
   begin
      if Filenames.is_Readable (Filename)
      then
         show_Status ("");
         show_Source (Filename);
      else
         show_Status ("'" & Filename & "' is no longer there: a later run may have removed it, or written its package elsewhere.");
      end if;
   end show_Spec;



   function on_message_Click (Self  : access Gtk_Widget_Record'Class;
                              Event : in     gdk.Event.Gdk_Event_Button) return Boolean
   --
   -- Goes to the place which the message under the pointer is about, if it is about one, or
   -- shows the spec which it tells of creating.
   --
   -- It is a click when the button comes up on the character which it went down on. Else the
   -- user is selecting text. A selection can not tell which, as a click on one is seen here
   -- before Gtk takes it away, as after Compile, or F8, has selected a message.
   --
   is
      pragma Unreferenced (Self);

      use type glib.Guint;

      Offset : Integer;
      Site   : gtk.Text_Iter.Gtk_Text_Iter;
   begin
      if Event.Button /= 1
      then
         return False;
      end if;

      Offset := message_Offset (Event);

      if        Offset < 0
        or else Offset /= press_Offset
      then
         return False;
      end if;

      the_Messages.Get_Iter_At_Offset (Site, glib.Gint (Offset));

      declare
         the_Place : constant Message.Place := Message.Place_of (message_At (Site));
      begin
         if the_Place.Length > 0
         then
            go_to (the_Place);

         elsif created_Spec (message_At (Site)) /= ""
         then
            show_Spec (created_Spec (message_At (Site)));
         end if;
      end;

      return False;     -- So that Gtk handles the click too.

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
         return False;
   end on_message_Click;



   procedure on_view_Scrolled (Self : access gtk.Adjustment.Gtk_Adjustment_Record'Class)
   --
   -- Of the text, the source or the messages, or its size changed, so that other matches may
   -- be in view.
   --
   is
      use type gtk.Adjustment.Gtk_Adjustment;
   begin
      if gtk.Adjustment.Gtk_Adjustment (Self) = text_View.Get_Vadjustment     -- So that the list of names points at the name.
      then
         complete_Soon;
      end if;

      if         find_Bar.Get_Visible
        and then gtk.Adjustment.Gtk_Adjustment (Self) = searched_View.Get_Vadjustment
      then
         if Searched = in_Messages
         then   mark_found_Soon;     -- As Gtk tells of this while it lays out the messages.
         else   mark_Visible;
         end if;
      end if;

   exception
      when E : others =>
         show_Status ("Unable to mark the matches: " & ada.Exceptions.exception_Message (E));
   end on_view_Scrolled;



   function on_view_Focus (Self  : access Gtk_Widget_Record'Class;
                           Event : in     gdk.Event.Gdk_Event_Focus) return Boolean
   --
   -- Of the text, the source or the messages, so that the find bar searches that which had the
   -- focus last.
   --
   is
      pragma Unreferenced (Event);
   begin
      if    Gtk_Widget (Self) = Gtk_Widget (source_View)   then search_in (in_Source);
      elsif Gtk_Widget (Self) = Gtk_Widget (messages_View) then search_in (in_Messages);
      else                                                      search_in (in_Text);
      end if;

      return False;

   exception
      when E : others =>
         show_Status ("Unable to search there: " & ada.Exceptions.exception_Message (E));
         return False;
   end on_view_Focus;



   function on_message_Press (Self  : access Gtk_Widget_Record'Class;
                              Event : in     gdk.Event.Gdk_Event_Button) return Boolean
   --
   -- Notes which message a menu is asked for on, as Gtk does not tell 'on_message_Menu', and
   -- where the left button goes down, for 'on_message_Click'.
   --
   is
      pragma Unreferenced (Self);

      use gtk.Enums;

      use type glib.Guint;

      X, Y    :         glib.Gint;
      Site    : aliased gtk.Text_Iter.Gtk_Text_Iter;
      Ignored :         Boolean;
   begin
      menu_Offset := -1;

      if Event.Button = 1
      then
         press_Offset := message_Offset (Event);
      end if;

      if Event.Button = 3
      then
         messages_View.Window_To_Buffer_Coords (Text_Window_Text, glib.Gint (Event.X),
                                                                  glib.Gint (Event.Y), X, Y);

         Ignored     := messages_View.Get_Iter_At_Location (Site'Access, X, Y);
         menu_Offset := Integer (gtk.Text_Iter.Get_Offset (Site));
      end if;

      return False;     -- So that Gtk shows the menu.
   end on_message_Press;



   function on_text_Press (Self  : access Gtk_Widget_Record'Class;
                           Event : in     gdk.Event.Gdk_Event_Button) return Boolean
   --
   -- Notes where the menu of the editor is asked for, as Gtk does not move the cursor there.
   --
   is
      pragma Unreferenced (Self);

      use gtk.Enums;

      use type glib.Guint;

      X, Y    :         glib.Gint;
      Site    : aliased gtk.Text_Iter.Gtk_Text_Iter;
      Ignored :         Boolean;
   begin
      text_Offset := -1;

      if Event.Button = 3
      then
         text_View.Window_To_Buffer_Coords (Text_Window_Text, glib.Gint (Event.X),
                                                              glib.Gint (Event.Y), X, Y);

         Ignored     := text_View.Get_Iter_At_Location (Site'Access, X, Y);
         text_Offset := Integer (gtk.Text_Iter.Get_Offset (Site));
      end if;

      return False;     -- So that Gtk shows the menu.
   end on_text_Press;



   procedure on_show_Source (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
   begin
      show_Source (to_String (source_Item_Record (Self.all).Filename));

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_show_Source;



   function source_Item_for (Name : in String) return gtk.Menu_Item.Gtk_Menu_Item
   --
   -- An item of the editor's menu, which shows the file that the interface file includes by
   -- the Name. It is found as swig4ada would find it, by the options as they are now.
   --
   is
      use ada.Directories;

      Folder   : constant String      := (if the_Filename = "" then current_Directory
                                                               else containing_Directory (to_String (the_Filename)));
      Found    : constant String      := Module.included_File (Name, Folder  => Folder,
                                                                     Options => options_Entry.Get_Text,
                                                                     Library => swig_Library_Folder);
      the_Item : constant source_Item := new source_Item_Record;
   begin
      if Found = ""
      then
         gtk.Menu_Item.Initialize_With_Label (the_Item, Name & " is not found");
         the_Item.Set_Sensitive (False);
      else
         gtk.Menu_Item.Initialize_With_Label (the_Item, "Show " & Name);
         the_Item.Filename := to_unbounded_String (Found);
         the_Item.Set_Tooltip_Text ("Show " & Found & " beside the editor, to be read");
         the_Item.On_Activate      (on_show_Source'Access);
      end if;

      return gtk.Menu_Item.Gtk_Menu_Item (the_Item);
   end source_Item_for;



   function switch_Line (Line : in glib.Gint) return String
   --
   -- Changes the '%include' of a header on the Line of the text, from zero, to an '%import', or
   -- the '%import' to an '%include' (Module.Switched), as an edit of the span which differs, so
   -- that the cursor keeps its place, and gives the line as it is now. Gives "" where the line
   -- is of neither, and is left as it is.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Moved   : Boolean;
   begin
      the_Text.Get_Iter_At_Line (Start, Line);
      the_End := Start;

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Moved);
      end if;

      declare
         Base     : constant glib.Gint := Get_Offset (Start);
         Old      : constant String    := the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         Switched : constant String    := Module.Switched (Old);
      begin
         if Switched = ""
         then
            return "";
         end if;

         declare
            Change : constant History.Replacement := History.Difference (Old, Switched);
         begin
            the_Text.Get_Iter_At_Offset (Start,   Base + glib.Gint (Change.Offset));
            the_Text.Get_Iter_At_Offset (the_End, Base + glib.Gint (Change.Offset + Change.Deleted));

            the_Text.Delete (Start, the_End);
            the_Text.Insert (Start, to_String (Change.Text));
         end;

         return Switched;
      end;
   end switch_Line;



   procedure on_switch_Inclusion (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Changes the '%include' of a header on the line of the item to an '%import', or the
   -- '%import' to an '%include', as one edit (switch_Line).
   --
   is
      Switched : unbounded_String;
   begin
      the_Text.Begin_User_Action;

      begin
         Switched := to_unbounded_String (switch_Line (switch_Item_Record (Self.all).Line));

      exception
         when others =>
            the_Text.End_User_Action;
            raise;
      end;

      the_Text.End_User_Action;

      if Switched = ""
      then
         show_Status ("The line no longer includes nor imports a header.");

      elsif Module.Name_in (to_String (Switched), "%include") /= ""
      then
         show_Status ("The header is included now, so that a run binds it.");

      else
         show_Status ("The header is imported now, so that a run gives but its types and macros.");
      end if;

   exception
      when E : others =>
         show_Error ("Unable to change the line." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_switch_Inclusion;



   function switch_Item_for (Offset : in Integer) return gtk.Menu_Item.Gtk_Menu_Item
   --
   -- An item of the editor's menu, which changes the '%include' of a header on the line of the
   -- Offset, or of the cursor where it is -1, to an '%import', or the '%import' to an '%include'.
   -- Its tooltip tells what an '%include' binds which an '%import' does not (inclusion_Tip).
   -- Null where the line is of neither.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Moved   : Boolean;
   begin
      if Offset < 0
      then   the_Text.Get_Iter_At_Mark   (Start, the_Text.Get_Insert);
      else   the_Text.Get_Iter_At_Offset (Start, glib.Gint (Offset));
      end if;

      Set_Line_Offset (Start, 0);
      the_End := Start;

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Moved);
      end if;

      declare
         Line       : constant String  := the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         is_Include : constant Boolean := Module.Name_in (Line, "%include") /= "";
         the_Item   : switch_Item;
         Tip        : unbounded_String;
      begin
         if Module.Switched (Line) = ""
         then
            return null;
         end if;

         begin
            Tip := to_unbounded_String (inclusion_Tip (Line, Number => Natural (Get_Line (Start)) + 1));

         exception
            when others =>     -- As where the header can not be read, which the item need not tell.
               null;
         end;

         the_Item      := new switch_Item_Record;
         the_Item.Line := Get_Line (Start);

         gtk.Menu_Item.Initialize_With_Label (the_Item, (if is_Include then "Change to an %import" else "Change to an %include"));

         the_Item.Set_Tooltip_Text (if    Tip /= ""  then to_String (Tip)
                                    elsif is_Include then "Change the line to an %import, which gives the types and macros of the header, but does not bind it"
                                    else                  "Change the line to an %include, which binds the header");
         the_Item.On_Activate (on_switch_Inclusion'Access);

         return gtk.Menu_Item.Gtk_Menu_Item (the_Item);
      end;
   end switch_Item_for;



   ---------------
   --- Fixing all
   --
   -- 'Fix all' makes the fixes of the latest run which can not be wrong (Fix.sure_Fix), as one
   -- edit, so one undo, and compiles again, round after round, until nothing more is sure to fix,
   -- or it has made 'max_Rounds'. Where the binding builds, the only such is of a type which
   -- swig4ada warns that nothing shows it (its warning 865), as it took it for a handle, whose
   -- declarations the headers have whole: since swig4ada 71bb9c3a, no check of the wrapper stops
   -- at such a type of a member, which the declarations let swig4ada lay out, as X11's Xft.h, whose
   -- 'XftCharSpec' is opaque without fontconfig's 'FcChar32'.
   --

   procedure end_Fixing (Built : in Boolean;   at_Most : in Boolean := False)
   is
      use ada.Characters.latin_1;

      Rounds : constant String := (if fixing_Rounds = 1 then "1 round" else ada.Strings.fixed.trim (fixing_Rounds'Image, ada.Strings.Left) & " rounds");
      Ending : constant String := (if    Built   then "after which the binding builds"
                                   elsif at_Most then "the most which it makes, and the binding does not build yet"
                                   else               "after which nothing more which the run tells of is sure to fix");
      Undone : constant String := (if    edited_Rounds = fixing_Rounds then (if fixing_Rounds = 1 then "one undo" else "each one undo")
                                   elsif edited_Rounds = 0             then "of the options, the libraries or the files alone, which undo does not take back"
                                   else                                     ada.Strings.fixed.trim (edited_Rounds'Image, ada.Strings.Left)
                                                                          & " of which changed the text, each one undo");
   begin
      fixing := False;

      if fixing_Rounds = 0
      then
         show_Status (if Built then "The binding builds: there is nothing to fix."
                               else "Nothing which the latest run tells of is sure to fix. Right click a message for what else may be done.");
      else
         add_Message (to_String (fixing_Log) & "Fix all made " & Rounds & " of fixes, " & Ending & "." & LF,
                      Progress => True);
         show_Status (  "Fix all made " & Rounds & " of fixes, " & Undone & ", " & Ending & "."
                      & (if Built then "" else " Right click a message for what else may be done."));
      end if;
   end end_Fixing;



   procedure fix_Round (or_Compile : in Boolean := False)
   --
   -- Makes the fixes which are sure, as one edit, and compiles again; else, where there are
   -- none, compiles where or_Compile, so that there are messages to fix, else ends.
   --
   is
      use ada.Characters.latin_1;

      Sure    : constant Fix.Item := Fix.sure_Fix (whole_Text (the_Messages), Within => run_Context,
                                                                              Text   => whole_Text (the_Text));
      Options : constant String   := options_Entry.Get_Text;
      Changed : constant Boolean  :=        (         Sure.Standard /= ""
                                              and then Module.with_Standard (Options, to_String (Sure.Standard)) /= Options)
                                     or else (Sure.Platform and then Module.with_Platform (Options) /= Options)
                                     or else (         Sure.Folder /= ""
                                              and then Module.with_Folder (Options, to_String (Sure.Folder)) /= Options)
                                     or else (for some Each of Sure.Defined => Module.with_Definition (Options, Each) /= Options)
                                     or else Fix.with_Linked (libraries_Entry.Get_Text, Sure) /= libraries_Entry.Get_Text
                                     or else (for some Each of Sure.Removed => ada.Directories.exists (Each));
   begin
      if Sure.Pieces.is_Empty and then not Changed
      then
         if or_Compile
         then
            compile;

            if not the_Generator.is_Running     -- As when it was not saved.
            then
               fixing := False;
            end if;
         else
            end_Fixing (Built => fixing_Built);
         end if;

         return;
      end if;

      if fixing_Rounds = max_Rounds
      then
         end_Fixing (Built => fixing_Built, at_Most => True);
         return;
      end if;

      fixing_Rounds := fixing_Rounds + 1;

      if not Sure.Pieces.is_Empty
      then
         edited_Rounds := edited_Rounds + 1;
      end if;

      the_Text.Begin_User_Action;     -- So that one undo takes back the whole round.

      begin
         apply (Sure);

      exception
         when others =>
            the_Text.End_User_Action;
            raise;
      end;

      the_Text.End_User_Action;

      declare
         Labels : constant String   := to_String (Sure.Label);
         First  :          Positive := Labels'First;
         Last   :          Natural;
      begin
         append (fixing_Log, "Fix all, round" & fixing_Rounds'Image & ":" & LF);

         while First <= Labels'Last     -- Each fix on a line of its own.
         loop
            Last := ada.Strings.fixed.Index (Labels, [1 => LF], From => First);
            Last := (if Last = 0 then Labels'Last else Last - 1);

            append (fixing_Log, "   " & Labels (First .. Last) & LF);
            First := Last + 2;
         end loop;
      end;

      compile;

      if not the_Generator.is_Running
      then
         fixing := False;
      end if;
   end fix_Round;



   function on_fix_Idle return Boolean
   is
   begin
      if        fixing
        and then the_Filename /= ""
        and then the_Filename  = run_Filename     -- As the user may have opened another file meanwhile.
      then
         fix_Round;
      else
         fixing := False;
      end if;

      return False;

   exception
      when E : others =>
         fixing := False;
         show_Error ("Unable to fix all." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
         return False;
   end on_fix_Idle;



   procedure fix_Soon
   is
      Idle : glib.Main.G_Source_Id;
      pragma Unreferenced (Idle);
   begin
      Idle := glib.Main.Idle_Add (on_fix_Idle'Access);
   end fix_Soon;



   procedure fix_All
   --
   -- Begins 'Fix all', by a round of fixes where the latest run is of the interface file, else
   -- by compiling it.
   --
   is
   begin
      if the_Generator.is_Running
      then
         show_Status ("A run is going on: ask for Fix all once it ends.");
         return;
      end if;

      fixing        := True;
      fixing_Rounds := 0;
      edited_Rounds := 0;
      fixing_Log    := null_unbounded_String;
      fixing_Built  := False;

      if        the_Filename  = ""
        or else the_Filename /= run_Filename
      then
         compile;

         if not the_Generator.is_Running
         then
            fixing := False;
         end if;
      else
         fix_Round (or_Compile => True);
      end if;

   exception
      when E : others =>
         fixing := False;
         show_Error ("Unable to fix all." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end fix_All;



   procedure on_fix_All (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      fix_All;
   end on_fix_All;



   procedure on_show_Declaration (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Shows the header which has the name, at the name. What the header declares is not read
   -- again, for the menu of the source.
   --
   is
      the_Item : declaration_Item_Record renames declaration_Item_Record (Self.all);
   begin
      show_Declaration (to_String (the_Item.Filename), the_Item.Line,
                        Name => to_String (the_Item.Name),
                        Note => to_String (the_Item.Note));

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_show_Declaration;



   function site_Item (Name : in String;   the_Site : in Site) return gtk.Menu_Item.Gtk_Menu_Item
   --
   -- An item which shows the_Site of the Name, as declaration_Site gives it, where it has a line.
   --
   is
      Filename : constant String           := to_String (the_Site.Filename);
      Header   : constant String           := ada.Directories.simple_Name (Filename);
      Found    : constant String           := to_String (the_Site.Found);
      Looked   : constant String           := (if the_Site.Looked_up = "" then Name else to_String (the_Site.Looked_up));
      Renamed  : constant String           := (if Looked = Name then "" else ", which a macro renames to " & Name);     -- Which swig4ada sees.
      Place    : constant String           := ", in " & Header & ", line" & the_Site.Line'Image;
      Outer    : constant String           := (if Found'Length < Looked'Length then Looked (Looked'First .. Looked'Last - Found'Length - 2)     -- The scopes of the Name which the header leaves out.
                                                                               else "");
      Scopes   : constant String           := (if ada.Strings.fixed.Index (Outer, "::") = 0 then "the scope " else "the scopes ") & Outer;
      the_Item : constant declaration_Item := new declaration_Item_Record;
   begin
      case the_Site.Kind
      is
         when Declared =>
            gtk.Menu_Item.Initialize_With_Label (the_Item, "Show the declaration of " & Found & Place);
            the_Item.Set_Tooltip_Text ("Show " & Filename & " beside the editor, at the declaration of " & Found & Renamed
                                       & (if Outer = "" then ""
                                                        else ". The header leaves out " & Scopes & ", as it may where a macro opens a namespace. "
                                                           & "Else the name may be out of date"));
            the_Item.Note := to_unbounded_String ("Line" & the_Site.Line'Image & " of " & Header & " declares " & Found & Renamed
                                                  & (if    Outer   = "" then "."
                                                     elsif Renamed = "" then ", which leaves out " & Scopes & "."
                                                     else                    ", and leaves out " & Scopes & "."));
         when Defined =>
            gtk.Menu_Item.Initialize_With_Label (the_Item, "Show the macro " & Name & Place);
            the_Item.Set_Tooltip_Text ("Show " & Filename & " beside the editor, at the '#define' of " & Name);
            the_Item.Note := to_unbounded_String ("Line" & the_Site.Line'Image & " of " & Header & " defines the macro " & Name & ".");

         when Named =>
            gtk.Menu_Item.Initialize_With_Label (the_Item, "Show where " & Name & " is named" & Place);
            the_Item.Set_Tooltip_Text (  "No header which this file binds is seen to declare " & Name & ", but a macro may, as on "
                                       & "this line, the first which names it. Show " & Filename & " beside the editor, at it");
            the_Item.Note := to_unbounded_String ("Line" & the_Site.Line'Image & " of " & Header & " names " & Name
                                                  & ", though no declaration of it is seen: a macro may declare it.");
      end case;

      the_Item.Filename := the_Site.Filename;
      the_Item.Line     := the_Site.Line;
      the_Item.Name     := the_Site.Found;
      the_Item.On_Activate (on_show_Declaration'Access);

      return gtk.Menu_Item.Gtk_Menu_Item (the_Item);
   end site_Item;



   function declaration_Item_for (Name : in String) return gtk.Menu_Item.Gtk_Menu_Item
   --
   -- An item of the editor's menu, which shows where the headers which the interface file binds
   -- declare the Name, or tells that they do not, as where the name is misspelt, or the library
   -- has changed it, so that a directive for it does nothing. Null where the interface file has
   -- no header to look in.
   --
   is
      the_Site : constant Site := declaration_Site (Name, bound_Headers);
   begin
      if not the_Site.has_Headers
      then
         return null;

      elsif the_Site.Line = 0
      then
         declare
            the_Item : constant gtk.Menu_Item.Gtk_Menu_Item := gtk.Menu_Item.Gtk_Menu_Item_New_With_Label (Name & " is declared in no header which this file binds");
         begin
            the_Item.Set_Tooltip_Text (  "Nor is it a macro of one, nor named in one. So a directive for it does nothing, unless "
                                       & "the interface file declares it itself.");
            the_Item.Set_Sensitive (False);
            return the_Item;
         end;
      end if;

      return site_Item (Name, the_Site);
   end declaration_Item_for;



   procedure find_Subprogram (Names    : in     Filenames.Vector;
                              Headers  : in     Filenames.Vector;
                              the_Site :    out Site;
                              Name     :    out unbounded_String)
   --
   -- Where the Headers have a subprogram which the latest run lost or gained, by the Names
   -- which C++ may give it, best first, as Bound.cpp_Names gives them: the first which a header
   -- declares, else the first whose macro one defines, else the first which a line of one has,
   -- as where a macro declares it (png) or pastes it together (gmp). The Name is that of them.
   --
   is
      Rank : Natural := 0;     -- How well the_Site has it, from 3 for a declaration down to none.
   begin
      the_Site := (has_Headers => not Headers.is_Empty,
                   others      => <>);
      Name     := null_unbounded_String;

      for Each of Names
      loop
         declare
            This      : constant Site    := declaration_Site (Each, Headers);
            this_Rank : constant Natural := (if This.Line = 0 then 0
                                             else (case This.Kind
                                                   is
                                                      when Declared => 3,
                                                      when Defined  => 2,
                                                      when Named    => 1));
         begin
            if this_Rank > Rank
            then
               the_Site := This;
               Name     := to_unbounded_String (Each);
               Rank     := this_Rank;

               exit when Rank = 3;
            end if;
         end;
      end loop;
   end find_Subprogram;



   procedure commented_Lines (Start    : out gtk.Text_Iter.Gtk_Text_Iter;
                              the_End  : out gtk.Text_Iter.Gtk_Text_Iter;
                              Selected : out Boolean)
   --
   -- The bounds of the lines of the editor which a toggle of comments acts on: those which the
   -- selection is on, but for the one which it ends at the start of, else that of the cursor.
   -- Each is whole, but for the end of the last.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Moved : Boolean;
   begin
      the_Text.Get_Selection_Bounds (Start, the_End, Selected);

      if         Selected
        and then Starts_Line (the_End)
        and then Get_Line (the_End) > Get_Line (Start)
      then
         Backward_Char (the_End, Moved);
      end if;

      the_Text.Get_Iter_At_Line (Start,   Get_Line (Start));
      the_Text.Get_Iter_At_Line (the_End, Get_Line (the_End));

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Moved);
      end if;
   end commented_Lines;



   procedure toggle_Comments
   --
   -- Puts the lines of 'commented_Lines' in a comment, or out of one where each is in one
   -- (Syntax.Toggled), as one edit of the span which differs, so that the cursor keeps its
   -- place on the line. Lines which were selected are selected again, so that a second toggle
   -- puts them back.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start    : Gtk_Text_Iter;
      the_End  : Gtk_Text_Iter;
      Selected : Boolean;
      Moved    : Boolean;
   begin
      commented_Lines (Start, the_End, Selected);

      declare
         first_Line : constant glib.Gint           := Get_Line   (Start);
         last_Line  : constant glib.Gint           := Get_Line   (the_End);
         Base       : constant glib.Gint           := Get_Offset (Start);
         Lines      : constant String              := the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         Commented  : constant Boolean             := Syntax.are_Commented (Lines);
         Change     : constant History.Replacement := History.Difference (Lines, Syntax.Toggled (Lines));
         Count      : constant glib.Gint           := last_Line - first_Line + 1;
      begin
         if Change.Deleted = 0 and Length (Change.Text) = 0
         then
            show_Status ("There is nothing on the line to put in a comment.");
            return;
         end if;

         the_Text.Get_Iter_At_Offset (Start,   Base + glib.Gint (Change.Offset));
         the_Text.Get_Iter_At_Offset (the_End, Base + glib.Gint (Change.Offset + Change.Deleted));

         the_Text.Begin_User_Action;
         the_Text.Delete (Start, the_End);
         the_Text.Insert (Start, to_String (Change.Text));
         the_Text.End_User_Action;

         if Selected
         then
            the_Text.Get_Iter_At_Line (Start,   first_Line);
            the_Text.Get_Iter_At_Line (the_End, last_Line);

            if not Ends_Line (the_End)
            then
               Forward_To_Line_End (the_End, Moved);
            end if;

            the_Text.Select_Range (Ins => the_End, Bound => Start);
         end if;

         show_Status (  (if Commented then "Took " else "Put ")
                      & (if Count = 1 then "the line" else ada.Strings.fixed.trim (Count'Image, ada.Strings.Left) & " lines")
                      & (if Commented then " out of a comment." else " in a comment."));
      end;
   end toggle_Comments;



   procedure move_Lines (Up : in Boolean)
   --
   -- Moves the lines of 'commented_Lines' up past the line ahead of them, or down past that
   -- after them (Syntax.Swapped), as one edit of the span which differs, and moves the cursor
   -- and the selection with them, a line, so that the lines may be moved on.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Ignored : Boolean;     -- Whether there is a selection, which is kept as it is.
   begin
      commented_Lines (Start, the_End, Selected => Ignored);

      declare
         first_Line : constant glib.Gint := Get_Line (Start);
         last_Line  : constant glib.Gint := Get_Line (the_End);
         Count      : constant glib.Gint := the_Text.Get_Line_Count;
         Step       : constant glib.Gint := (if Up then -1 else 1);

         Cursor     : Gtk_Text_Iter;
         Bound      : Gtk_Text_Iter;
         Middle     : Gtk_Text_Iter;     -- Where the First ends and the Second begins.
      begin
         if        (Up     and then first_Line = 0)
           or else (not Up and then last_Line  = Count - 1)
         then
            show_Status ("The line" & (if first_Line = last_Line then " is" else "s are") & " already at the " & (if Up then "start." else "end."));
            return;
         end if;

         the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);
         the_Text.Get_Iter_At_Mark (Bound,  the_Text.Get_Selection_Bound);

         declare
            cursor_Line   : constant glib.Gint := Get_Line        (Cursor) + Step;
            cursor_Offset : constant glib.Gint := Get_Line_Offset (Cursor);
            bound_Line    : constant glib.Gint := Get_Line        (Bound)  + Step;
            bound_Offset  : constant glib.Gint := Get_Line_Offset (Bound);
         begin
            the_Text.Get_Iter_At_Line (Start,  (if Up then first_Line - 1 else first_Line));
            the_Text.Get_Iter_At_Line (Middle, (if Up then first_Line     else last_Line + 1));

            declare
               past_Last : constant glib.Gint := (if Up then last_Line + 1 else last_Line + 2);     -- The line just past what is swapped.
            begin
               if past_Last < Count
               then   the_Text.Get_Iter_At_Line (the_End, past_Last);
               else   the_Text.Get_End_Iter     (the_End);
               end if;
            end;

            declare
               Base   : constant glib.Gint           := Get_Offset (Start);
               First  : constant String              := the_Text.Get_Text (Start,  Middle,  Include_Hidden_Chars => True);
               Second : constant String              := the_Text.Get_Text (Middle, the_End, Include_Hidden_Chars => True);
               Change : constant History.Replacement := History.Difference (First & Second, Syntax.Swapped (First, Second));
            begin
               the_Text.Get_Iter_At_Offset (Start,   Base + glib.Gint (Change.Offset));
               the_Text.Get_Iter_At_Offset (the_End, Base + glib.Gint (Change.Offset + Change.Deleted));

               the_Text.Begin_User_Action;
               the_Text.Delete (Start, the_End);
               the_Text.Insert (Start, to_String (Change.Text));
               the_Text.End_User_Action;
            end;

            the_Text.Get_Iter_At_Line_Offset (Cursor, cursor_Line, cursor_Offset);
            the_Text.Get_Iter_At_Line_Offset (Bound,  bound_Line,  bound_Offset);
            the_Text.Select_Range (Ins => Cursor, Bound => Bound);
            text_View.Scroll_Mark_Onscreen (the_Text.Get_Insert);
         end;
      end;
   end move_Lines;



   function on_text_Tooltip (Self          : access Gtk_Widget_Record'Class;
                             X             : in     glib.Gint;
                             Y             : in     glib.Gint;
                             Keyboard_Mode : in     Boolean;
                             Tooltip       : not null access glib.Object.GObject_Record'Class) return Boolean
   --
   -- Explains the directive under the pointer, or the library file which an '%include' there
   -- names, as the insert menu does (Directive.Explanation_at), and, on the line of an '%include'
   -- or '%import' of a header, tells what an '%include' of it binds (inclusion_Tip); else tells
   -- where the name there is declared (name_Tip). True is returned where there is something to
   -- tell, so that the tooltip shows. Gtk asks again as the pointer moves, so the latest name's
   -- is kept.
   --
   is
      pragma Unreferenced (Self);

      use gtk.Text_Iter;

      use type glib.Gint;

      Buffer_X : glib.Gint;
      Buffer_Y : glib.Gint;
      Site     : aliased Gtk_Text_Iter;
      Start    : Gtk_Text_Iter;
      the_End  : Gtk_Text_Iter;
      Ignored  : Boolean;
   begin
      if Keyboard_Mode     -- As by Ctrl+F1, where the pointer is not.
      then
         return False;
      end if;

      text_View.Window_To_Buffer_Coords (gtk.Enums.Text_Window_Widget, X, Y, Buffer_X, Buffer_Y);

      if        Buffer_X < 0     -- Over the numbers of the lines.
        or else not text_View.Get_Iter_At_Location (Site'Access, Buffer_X, Buffer_Y)
      then
         return False;
      end if;

      Start := Site;
      Set_Line_Offset (Start, 0);
      the_End := Start;

      if not Ends_Line (the_End)
      then
         Forward_To_Line_End (the_End, Ignored);
      end if;

      declare
         Line        : constant String  := the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         Index       : constant Integer := Line'First + Integer (Get_Line_Index (Site));     -- In bytes, as Directive reads the Line.
         Explanation : constant String  := (if Index > Line'Last then "" else Directive.Explanation_at (Line, Index));
         Included    : constant String  := (if Index > Line'Last then "" else inclusion_Tip (Line, Number => Natural (Get_Line (Site)) + 1));
      begin
         if Explanation /= "" or else Included /= ""
         then
            gtk.Tooltip.Gtk_Tooltip (Tooltip).Set_Text (  Explanation
                                                        & (if Explanation /= "" and then Included /= "" then ada.Characters.latin_1.LF
                                                                                                              & ada.Characters.latin_1.LF
                                                                                                         else "")
                                                        & Included);
            return True;
         end if;

         declare
            Name : constant String := (if Index > Line'Last then "" else Directive.Name_at (Line, Index));
         begin
            if        Name = ""
              or else Declaration.is_Keyword (last_Part (Name))     -- As the editor's menu passes these over.
              or else ada.Strings.fixed.Index (Name, "~") /= 0
            then
               return False;
            end if;

            if tip_Key /= Name & ada.Characters.latin_1.LF & Line
            then
               declare
                  Read : Boolean;
               begin
                  tip_Text := to_unbounded_String (name_Tip (Name, Line, Read));
                  tip_Key  := (if Read then to_unbounded_String (Name & ada.Characters.latin_1.LF & Line)     -- Else it is asked again.
                                       else null_unbounded_String);
               end;
            end if;

            if tip_Text = ""
            then
               return False;
            end if;

            gtk.Tooltip.Gtk_Tooltip (Tooltip).Set_Markup (to_String (tip_Text));
            return True;
         end;
      end;

   exception
      when E : others =>
         show_Status ("Unable to explain what is under the pointer: " & ada.Exceptions.exception_Message (E));
         return False;
   end on_text_Tooltip;



   function on_source_Tooltip (Self          : access Gtk_Widget_Record'Class;
                               X             : in     glib.Gint;
                               Y             : in     glib.Gint;
                               Keyboard_Mode : in     Boolean;
                               Tooltip       : not null access glib.Object.GObject_Record'Class) return Boolean
   --
   -- Tells, of a line which is dimmed as swig4ada does not see it (dim_Unseen), the directive of
   -- the part which it is within. True is returned where it is so, so that the tooltip shows.
   --
   is
      pragma Unreferenced (Self);

      use gtk.Text_Iter;

      use type glib.Gint;

      Buffer_X : glib.Gint;
      Buffer_Y : glib.Gint;
      Site     : aliased Gtk_Text_Iter;


      function Directive_at (Line : in Positive) return String
      --
      -- That of the Line of the source, as it has it, and the Line.
      --
      is
         Start   : Gtk_Text_Iter;
         the_End : Gtk_Text_Iter;
         Ignored : Boolean;
      begin
         the_Source.Get_Iter_At_Line (Start, glib.Gint (Line) - 1);
         the_End := Start;

         if not Ends_Line (the_End)
         then
            Forward_To_Line_End (the_End, Ignored);
         end if;

         return "'" & ada.Strings.fixed.Trim (the_Source.Get_Text (Start, the_End, Include_Hidden_Chars => True), ada.Strings.Both)
              & "' of line" & Line'Image;
      end Directive_at;

   begin
      if        Keyboard_Mode
        or else source_Unseen.is_Empty
      then
         return False;
      end if;

      source_View.Window_To_Buffer_Coords (gtk.Enums.Text_Window_Widget, X, Y, Buffer_X, Buffer_Y);

      if        Buffer_X < 0     -- Over the numbers of the lines.
        or else not source_View.Get_Iter_At_Location (Site'Access, Buffer_X, Buffer_Y)
      then
         return False;
      end if;

      declare
         Unseen : Header.Unseen_Lines renames source_Unseen.constant_Reference;
         Line   : constant Positive := Natural (Get_Line (Site)) + 1;
      begin
         if        Line not in Unseen'Range
           or else Unseen (Line).Part = 0
         then
            return False;
         end if;

         gtk.Tooltip.Gtk_Tooltip (Tooltip).Set_Text (  "swig4ada does not see this line, as it reads the header where the interface file comes to it:"
                                                     & " it is within the part of " & Directive_at (Unseen (Line).Part)
                                                     & (if Unseen (Line).Opened = Unseen (Line).Part then ""
                                                                                                     else ", after " & Directive_at (Unseen (Line).Opened))
                                                     & ".");
         return True;
      end;

   exception
      when E : others =>
         show_Status ("Unable to explain the line under the pointer: " & ada.Exceptions.exception_Message (E));
         return False;
   end on_source_Tooltip;



   procedure on_toggle_Comments (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      toggle_Comments;

   exception
      when E : others =>
         show_Error ("Unable to change the comments." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_toggle_Comments;



   function comment_Item return gtk.Menu_Item.Gtk_Menu_Item
   --
   -- To put the lines of 'commented_Lines' in a comment, or out of one, as its label tells.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start    : Gtk_Text_Iter;
      the_End  : Gtk_Text_Iter;
      Selected : Boolean;
   begin
      commented_Lines (Start, the_End, Selected);

      declare
         Lines    : constant String                     := the_Text.Get_Text (Start, the_End, Include_Hidden_Chars => True);
         Several  : constant Boolean                    := Get_Line (the_End) > Get_Line (Start);
         the_Item : constant gtk.Menu_Item.Gtk_Menu_Item := gtk.Menu_Item.Gtk_Menu_Item_New_With_Label
                                                            (  (if Syntax.are_Commented (Lines) then "Take the line" & (if Several then "s" else "") & " out of a comment"
                                                                                                else "Put the line"  & (if Several then "s" else "") & " in a comment")
                                                             & " (Ctrl+/)");
      begin
         the_Item.On_Activate (on_toggle_Comments'Access);
         return the_Item;
      end;
   end comment_Item;



   procedure on_move_Up (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      move_Lines (Up => True);

   exception
      when E : others =>
         show_Error ("Unable to move the lines." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_move_Up;



   procedure on_move_Down (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      move_Lines (Up => False);

   exception
      when E : others =>
         show_Error ("Unable to move the lines." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_move_Down;



   function move_Item (Up : in Boolean) return gtk.Menu_Item.Gtk_Menu_Item
   --
   -- To move the lines of 'commented_Lines' up, or down, a line. It is greyed out where they are
   -- at the start, or the end.
   --
   is
      use gtk.Text_Iter;

      use type glib.Gint;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
      Ignored : Boolean;
   begin
      commented_Lines (Start, the_End, Selected => Ignored);

      declare
         Several  : constant Boolean                    := Get_Line (the_End) > Get_Line (Start);
         the_Item : constant gtk.Menu_Item.Gtk_Menu_Item := gtk.Menu_Item.Gtk_Menu_Item_New_With_Label
                                                            ("Move the line" & (if Several then "s" else "")
                                                             & (if Up then " up (Alt+Up)" else " down (Alt+Down)"));
      begin
         the_Item.Set_Sensitive (if Up then Get_Line (Start)   > 0
                                       else Get_Line (the_End) < the_Text.Get_Line_Count - 1);
         the_Item.On_Activate   (if Up then on_move_Up  'Access
                                       else on_move_Down'Access);
         return the_Item;
      end;
   end move_Item;



   procedure on_text_Menu (Self  : access Gtk_Text_View_Record'Class;
                           Popup : not null access Gtk_Widget_Record'Class)
   --
   -- Puts the directives ahead of what Gtk has in the menu, and the file which the line names
   -- in an include, where it names one, with the change of an '%include' of a header to an
   -- '%import', or back, or else where the name there is declared, the toggle of comments, and
   -- the moves of the lines.
   --
   is
      pragma Unreferenced (Self);

      use
           gtk.Menu,
           gtk.Menu_Item,
           gtk.Separator_Menu_Item;

      Menu      : Gtk_Menu_Record'Class renames Gtk_Menu_Record'Class (Popup.all);
      the_Item  : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Insert");
      Complete  : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Complete the name (Ctrl+Space)");
      Included  : constant String        := included_At (text_Offset);
      Name      : constant String        := Name_in (the_Text, text_Offset);
      Place     : constant Integer       := text_Offset;
   begin
      the_Item.Set_Submenu (insert_Menu (text_Offset));
      complete_Place := text_Offset;
      text_Offset    := -1;

      Complete.Set_Tooltip_Text ("List the names which the headers declare or define, which may be what has been typed of one there");
      Complete.On_Activate      (on_complete_Item'Access);

      Menu.Prepend (Gtk_Separator_Menu_Item_New);

      if Included /= ""
      then
         declare
            Switch : constant Gtk_Menu_Item := switch_Item_for (Place);
         begin
            if Switch /= null
            then
               Menu.Prepend (Switch);
            end if;
         end;

         Menu.Prepend (source_Item_for (Included));

      elsif     Name /= ""
        and then not Declaration.is_Keyword (last_Part (Name))           -- As 'operator' of 'Foo::operator=='.
        and then ada.Strings.fixed.Index (Name, "~") = 0                -- A destructor, which no declaration is seen to declare by that name.
      then
         begin
            declare
               Declared : constant Gtk_Menu_Item := declaration_Item_for (Name);
            begin
               if Declared /= null
               then
                  Menu.Prepend (Declared);
               end if;
            end;

         exception
            when E : others =>
               show_Status ("Unable to look for the declaration of " & Name & ": " & ada.Exceptions.exception_Message (E));
         end;
      end if;

      Menu.Prepend (move_Item (Up => False));
      Menu.Prepend (move_Item (Up => True));
      Menu.Prepend (comment_Item);
      Menu.Prepend (Complete);
      Menu.Prepend (the_Item);
      Menu.Show_All;

   exception
      when E : others =>
         show_Status ("Unable to offer the directives: " & ada.Exceptions.exception_Message (E));
   end on_text_Menu;



   procedure on_Fix (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
   begin
      apply (fix_Item_Record (Self.all).the_Fix);

   exception
      when E : others =>
         show_Error ("Unable to make the fix." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_Fix;



   procedure apply (Edits : in Directive.edit_Vectors.Vector;   Text : in String)
   --
   -- To the text, as one edit, so that one undo puts all back. The Text is the whole of it, and
   -- the Edits are the last first, as Directive gives them, so that each leaves the places of
   -- those after it as they are. The cursor is put at the first in the text.
   --
   is
      use gtk.Text_Iter;

      Start   : Gtk_Text_Iter;
      the_End : Gtk_Text_Iter;
   begin
      if Edits.is_Empty
      then
         return;
      end if;

      the_Text.Begin_User_Action;

      for Each of Edits
      loop
         the_Text.Get_Iter_At_Offset (Start,   Characters_in (Text (Text'First .. Each.Place.First - 1)));
         the_Text.Get_Iter_At_Offset (the_End, Characters_in (Text (Text'First .. Each.Place.Last)));
         the_Text.Delete (Start, the_End);

         if Each.By /= ""
         then
            the_Text.Insert (Start, to_String (Each.By));
         end if;
      end loop;

      the_Text.End_User_Action;

      the_Text.Get_Iter_At_Offset (Start, Characters_in (Text (Text'First .. Edits.last_Element.Place.First - 1)));
      the_Text.Place_Cursor (Start);
      reveal_Cursor;
   end apply;



   procedure on_name_Fix (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Changes the name of the directive, or removes the directive, as one edit, then checks the
   -- names again, so that the messages fit the text as it now is. The directive is found again,
   -- as the text may have changed since the names were checked.
   --
   is
      the_Item : name_Item_Record renames name_Item_Record (Self.all);

      Name  : constant String                         := to_String (the_Item.Name);
      To    : constant String                         := to_String (the_Item.To);
      Text  : constant String                         := whole_Text (the_Text);
      Names : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Index : constant Natural                        := Directive.nearest (Names, Name, the_Item.Line);
   begin
      if Index = 0
      then
         show_Status ("No directive of the interface file names " & Name & " now.");
         return;
      end if;

      declare
         the_Named : constant Directive.Named  := Names (Index);
         Span      : constant Directive.Extent := (if To = "" then Directive.Removal_of (the_Named, Text)
                                                              else the_Named.Place);
      begin
         apply ([Directive.Edit' (Place => Span,
                                  By    => the_Item.To,
                                  Name  => the_Named.Name)],
                Text);

         check_Names (Before => (if To = "" then "Removed the directive of " & Name
                                            else "Changed " & Name & " to " & To)
                                & ", on line" & the_Named.Line'Image & ". ");
         hold_Note;
      end;

   exception
      when E : others =>
         show_Error ("Unable to change the directive." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_name_Fix;



   procedure make_Every (Changes : in Directive.change_Vectors.Vector;   Verb : in String;
                                                                          Noun : in String;
                                                                          How  : in String)
   --
   -- Makes the Changes of the names which the latest check found, as one edit, then checks the
   -- names again. Each is told of among the messages, ahead of those of the check, so that it can
   -- be gone to, at the line which is now where it was, and all are told of in the status, as
   -- 'Changed 5 names, each to its one near name.', by the Verb, the Noun and How.
   --
   is
      use ada.Strings.fixed;

      LF : constant Character := ada.Characters.latin_1.LF;

      Filename : constant String                        := ada.Directories.simple_Name (to_String (the_Filename));
      Text     : constant String                        := whole_Text (the_Text);
      Edits    : constant Directive.edit_Vectors.Vector := Directive.Edits_for (Changes, Text);
      Done     :          unbounded_String;
      Gone     :          Natural := 0;                                                              -- The lines which are taken out ahead of the edit.
   begin
      for Each of reverse Edits     -- In the order of the text.
      loop
         declare
            Line : constant Positive := Count (Text (Text'First .. Each.Place.First - 1), [1 => LF]) + 1 - Gone;
         begin
            if Each.By = ""
            then
               append (Done, Directive.removed_Message (Filename, Line, Name => to_String (Each.Name)) & LF);
               Gone := Gone + Count (Text (Each.Place.First .. Each.Place.Last), [1 => LF]);
            else
               append (Done, Directive.changed_Message (Filename, Line, From => to_String (Each.Name),
                                                                         To   => to_String (Each.By)) & LF);
            end if;
         end;
      end loop;

      apply (Edits, Text);
      check_Names (Before => Verb & Edits.Length'Image & " " & Noun & (if Natural (Edits.Length) = 1 then "" else "s") & ", " & How & ". ",
                   Done   => to_String (Done));
      hold_Note;
   end make_Every;



   procedure on_every_Change (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Of each name which has but one near name, as the latest check found them, to it.
   --
   is
      pragma Unreferenced (Self);
   begin
      make_Every (sure_Changes, Verb => "Changed",
                                Noun => "name",
                                How  => "each to its one near name");

   exception
      when E : others =>
         show_Error ("Unable to change the names." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_every_Change;



   procedure on_every_Rename (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Of each name which a macro renames after its directive, as the latest check found them, to
   -- the name which swig4ada sees.
   --
   is
      pragma Unreferenced (Self);
   begin
      make_Every (renamed_Changes, Verb => "Changed",
                                   Noun => "name",
                                   How  => "each to the name which swig4ada sees");

   exception
      when E : others =>
         show_Error ("Unable to change the names." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_every_Rename;



   procedure on_every_Removal (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Of the directive of each name which has no near name, as the latest check found them.
   --
   is
      pragma Unreferenced (Self);
   begin
      make_Every (gone_Changes, Verb => "Removed",
                                Noun => "directive",
                                How  => "of names which have no near name");

   exception
      when E : others =>
         show_Error ("Unable to remove the directives." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_every_Removal;



   procedure on_go_to_Directive (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   --
   -- Selects the name which the directive acts on, in the editor, so that its own menu goes back
   -- to the declaration. The directive is found again, nearest to its line, as the menu is made
   -- from the marks, which the text may have left behind.
   --
   is
      use gtk.Text_Iter;

      the_Item : acting_Item_Record renames acting_Item_Record (Self.all);
      Name     : constant String                         := to_String (the_Item.Name);
      Text     : constant String                         := whole_Text (the_Text);
      Names    : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      Index    : constant Natural                        := Directive.nearest (Names, Name, the_Item.Line);
      Start    :          Gtk_Text_Iter;
      the_End  :          Gtk_Text_Iter;
   begin
      if Index = 0
      then
         show_Status ("The interface file no longer has a directive which acts on " & Name & ".");
         return;
      end if;

      the_Text.Get_Iter_At_Offset (Start,   Characters_in (Text (Text'First .. Names (Index).Place.First - 1)));
      the_Text.Get_Iter_At_Offset (the_End, Characters_in (Text (Text'First .. Names (Index).Place.Last)));
      the_Text.Select_Range       (Start, the_End);
      reveal_Cursor;

      show_Status ("Line" & Names (Index).Line'Image & " of the interface file acts on " & Name & ".");

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_go_to_Directive;



   procedure on_go_to_Message (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      the_Item : message_Item_Record renames message_Item_Record (Self.all);
   begin
      select_Message (the_Item.Line);
      messages_View.Grab_Focus;
      show_Status ("Right click the message, or press Shift+F10, for what may be done about it.");

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_go_to_Message;



   procedure prepend_Fixes (Menu : in out gtk.Menu.Gtk_Menu_Record'Class;   Message   : in String;
                                                                             Separated : in Boolean)
   --
   -- Puts an item for each fix of the Message ahead of what the Menu has, in their order, with
   -- a separator after them where they are Separated and there are any.
   --
   is
      the_Fixes : constant Fix.Vector := Fixes_for (Message);
   begin
      if         Separated
        and then not the_Fixes.is_Empty
      then
         Menu.Prepend (gtk.Separator_Menu_Item.Gtk_Separator_Menu_Item_New);
      end if;

      for Each of reverse the_Fixes
      loop
         declare
            the_Item  : constant fix_Item := new fix_Item_Record;
            the_Label : Gtk_Label;
         begin
            gtk.Menu_Item.Initialize_With_Label (the_Item, to_UTF_8 (to_String (Each.Label)));

            the_Label := Gtk_Label (the_Item.Get_Child);
            the_Label.Set_Ellipsize       (pango.Layout.Ellipsize_End);     -- A declaration may be of any length.
            the_Label.Set_Max_Width_Chars (100);

            the_Item.the_Fix := Each;
            the_Item.On_Activate (on_Fix'Access);
            Menu.Prepend (the_Item);
         end;
      end loop;
   end prepend_Fixes;



   procedure prepend_Warnings (Menu   : in out gtk.Menu.Gtk_Menu_Record'Class;
                               Chosen : in     source_Warning_Vectors.Vector)
   --
   -- Puts an item for each of the Chosen messages, which goes to it, followed by its fixes,
   -- ahead of what the Menu has, with a separator after them where there are any.
   --
   is
   begin
      if Chosen.is_Empty
      then
         return;
      end if;

      Menu.Prepend (gtk.Separator_Menu_Item.Gtk_Separator_Menu_Item_New);

      for Each of reverse Chosen
      loop
         prepend_Fixes (Menu, to_String (Each.Text), Separated => False);

         declare
            the_Item  : constant message_Item := new message_Item_Record;
            the_Label : gtk.Label.Gtk_Label;
         begin
            gtk.Menu_Item.Initialize_With_Label (the_Item, to_String (Each.Text));

            the_Label := gtk.Label.Gtk_Label (the_Item.Get_Child);
            the_Label.Set_Ellipsize       (pango.Layout.Ellipsize_End);
            the_Label.Set_Max_Width_Chars (100);

            the_Item.Line := Each.Message;
            the_Item.Set_Tooltip_Text ("Go to this message, among those of the latest run");
            the_Item.On_Activate      (on_go_to_Message'Access);
            Menu.Prepend (the_Item);
         end;
      end loop;
   end prepend_Warnings;



   procedure on_message_Menu (Self  : access Gtk_Text_View_Record'Class;
                              Popup : not null access Gtk_Widget_Record'Class)
   --
   -- Puts what may be done about the message ahead of what Gtk has in the menu, such as 'Copy',
   -- or the spec which it tells of creating.
   --
   is
      pragma Unreferenced (Self);

      use
           gtk.Menu,
           gtk.Menu_Item,
           gtk.Separator_Menu_Item;

      Menu : Gtk_Menu_Record'Class renames Gtk_Menu_Record'Class (Popup.all);
      Site : gtk.Text_Iter.Gtk_Text_Iter;


      procedure add_Fixes (Message : in String)
      is
      begin
         prepend_Fixes (Menu, Message, Separated => True);
         Menu.Show_All;
      end add_Fixes;


      procedure add_name_Fixes (the_Message : in String)
      --
      -- For a name which no header declares, as 'Check names' tells of: to change it to each name
      -- near it which they do declare, and to remove its directive. For one which a header
      -- declares only where swig4ada does not see it: to show that, and to remove its directive.
      -- For one which a macro renames after the directive: to change it to the name which
      -- swig4ada sees.
      --
      is
         Unseen    : constant String                         := Directive.unseen_Name (the_Message);
         Renamed   : constant String                         := Directive.renamed_Name (the_Message);
         Name      : constant String                         := Directive.undeclared_Name (the_Message) & Unseen & Renamed;     -- Two of which are "".
         the_Place : constant Message.Place                  := Message.Place_of (the_Message);
         Text      : constant String                         := whole_Text (the_Text);
         Names     : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
         Index     :          Natural;
         Near      :          Declaration.near_Vectors.Vector;


         procedure prepend_Item (Label : in String;   To : in String)
         is
            the_Item  : constant name_Item := new name_Item_Record;
            the_Label : Gtk_Label;
         begin
            Initialize_With_Label (the_Item, Label);

            the_Label := Gtk_Label (the_Item.Get_Child);
            the_Label.Set_Ellipsize       (pango.Layout.Ellipsize_End);     -- A directive may be of any length.
            the_Label.Set_Max_Width_Chars (100);

            the_Item.Name := to_unbounded_String (Name);
            the_Item.Line := Integer'Max (1, the_Place.Line);
            the_Item.To   := to_unbounded_String (To);
            the_Item.On_Activate (on_name_Fix'Access);
            Menu.Prepend (the_Item);
         end prepend_Item;

      begin
         if        the_Generator.is_Running
           or else the_Place.Length = 0
           or else not is_Edited (place_File (the_Place))
         then
            return;
         end if;

         Index := Directive.nearest (Names, Name, Line => Integer'Max (1, the_Place.Line));

         if Index = 0     -- It has been removed since.
         then
            return;
         end if;

         Menu.Prepend (Gtk_Separator_Menu_Item_New);

         if Renamed /= ""
         then
            if Natural (renamed_Changes.Length) > 1     -- One alone is offered by its own message.
            then
               declare
                  the_Item : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Change every name which a macro renames after its directive ("
                                                                                     & ada.Strings.fixed.Trim (renamed_Changes.Length'Image, ada.Strings.Left)
                                                                                     & " of them)");
               begin
                  the_Item.On_Activate (on_every_Rename'Access);
                  Menu.Prepend (the_Item);
               end;
            end if;

            prepend_Item ("Change the name to " & Directive.renamed_To (the_Message),   To => Directive.renamed_To (the_Message));
            Menu.Show_All;
            return;
         end if;

         if Unseen /= ""
         then
            prepend_Item ("Remove the directive: " & directive_Label (Names (Index), Text),   To => "");

            declare
               the_Site : constant main_Window.Site := declaration_Site (Name, bound_Headers);     -- Not the place of the menu, which this name has here.
            begin
               if the_Site.Line /= 0
               then
                  Menu.Prepend (site_Item (Name, the_Site));
               end if;
            end;

            Menu.Show_All;
            return;
         end if;

         Near := near_Names (Name, bound_Headers);

         if Natural (gone_Changes.Length) > 1     -- One alone is offered by its own message.
         then
            declare
               the_Item : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Remove every directive whose name has no near name ("
                                                                                  & ada.Strings.fixed.Trim (gone_Changes.Length'Image, ada.Strings.Left)
                                                                                  & " of them)");
            begin
               the_Item.On_Activate (on_every_Removal'Access);
               Menu.Prepend (the_Item);
            end;
         end if;

         prepend_Item ("Remove the directive: " & directive_Label (Names (Index), Text),   To => "");

         if Natural (sure_Changes.Length) > 1     -- One alone is offered by its own message.
         then
            declare
               the_Item : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Change every name which has one near name ("
                                                                                  & ada.Strings.fixed.Trim (sure_Changes.Length'Image, ada.Strings.Left)
                                                                                  & " of them)");
            begin
               the_Item.On_Activate (on_every_Change'Access);
               Menu.Prepend (the_Item);
            end;
         end if;

         for Each of reverse Near
         loop
            prepend_Item ("Change the name to " & to_String (Each.Name),   To => to_String (Each.Name));
         end loop;

         Menu.Show_All;
      end add_name_Fixes;

      type listed_Kind is (Lost, Gained, Unbound);

      procedure add_listed_Items (Subprogram : in String;   Kind  : in listed_Kind;
                                                            Names : in Filenames.Vector)
      --
      -- For a subprogram which the latest run lost, or gained, of the Ada name, or for what it
      -- did not bind (Coverage), of the C or C++ name, which C++ may give the Names, best first:
      -- to show its declaration, to go to each directive of the interface file which acts on it,
      -- as an '%ignore' which leaves it out, or one which leaves out or renames its class, and to
      -- go to each message of the run about its declaration, as of a type which it uses that is
      -- not known, with the fixes of each.
      --
      is
         package Item_Vectors is new ada.Containers.Vectors (Positive, Gtk_Menu_Item);

         is_Lost  : constant Boolean          := Kind /= Gained;
         Headers  : constant Filenames.Vector := bound_Headers;
         Items    :          Item_Vectors.Vector;
         Warnings :          source_Warning_Vectors.Vector;
         the_Site :          main_Window.Site;     -- Not the place of the menu, which this name has here.
         Name     :          unbounded_String;


         procedure add_greyed (Label : in String;   Tip : in String)
         is
            the_Item : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label (Label);
         begin
            the_Item.Set_Tooltip_Text (Tip);
            the_Item.Set_Sensitive    (False);
            Items.append (the_Item);
         end add_greyed;


         procedure add_spec_Item
         --
         -- For a subprogram gained: to show its declaration in the spec which the run wrote.
         --
         is
            Name : constant String := Bound.spec_Name (Subprogram);
            Spec : constant String := (if Name = "" then ""
                                                    else Compiler.specs_Folder (to_String (run_Filename), to_String (run_Options)) & "/" & Name);
         begin
            if        Spec = ""
              or else not Filenames.is_Readable (Spec)
            then
               add_greyed ("Its spec, " & Name & ", is no longer there",
                           "A later run may have removed it, or written its package elsewhere");
               return;
            end if;

            declare
               Line     : constant Natural          := Bound.declared_At (text_File.load (Spec), Subprogram);
               Own      : constant String           := Subprogram (ada.Strings.fixed.Index (Subprogram, ".", Going => ada.Strings.Backward) + 1
                                                                   .. Subprogram'Last);
               the_Item : constant declaration_Item := new declaration_Item_Record;
            begin
               if Line = 0
               then
                  add_greyed (Name & " does not declare " & Own & " now",
                              "A later run may have written it again");
                  return;
               end if;

               gtk.Menu_Item.Initialize_With_Label (the_Item, "Show it in " & Name & ", line" & Line'Image);
               the_Item.Set_Tooltip_Text ("Show the spec which the run wrote beside the editor, at the declaration of " & Own);

               the_Item.Filename := to_unbounded_String (Spec);
               the_Item.Line     := Line;
               the_Item.Name     := to_unbounded_String (Own);
               the_Item.Note     := to_unbounded_String ("Line" & Line'Image & " of " & Name & " declares " & Subprogram & ".");
               the_Item.On_Activate (on_show_Declaration'Access);

               Items.append (Gtk_Menu_Item (the_Item));
            end;
         end add_spec_Item;


         procedure add_Directives
         --
         -- Those which act on the declaration, as the marks of the source tell, and those which
         -- leave out or rename its class, at most three.
         --
         is
            use type Directive.named_Kind;

            Text   : constant String                           := whole_Text (the_Text);
            Dirs   : constant Directive.named_Vectors.Vector   := Directive.Names_in (Text);
            Header : constant String                           := to_String (the_Site.Filename);
            Lines  : constant Declaration.line_Vectors.Vector  := source_Lines (to_String (Name), the_Site, Header);     -- Each overload.
            Uses   : constant Declaration.Use_Vector           := known_Headers (Header).the_Uses;
            Found  : constant String                           := to_String (the_Site.Found);
            Member : constant String                           := last_Part (Found);
            Scope  : constant String                           := (if Member'Length < Found'Length then Found (Found'First .. Found'Last - Member'Length - 2)
                                                                                                    else "");
            Count  :          Natural                          := 0;


            function ends_with (Text : in String;   Suffix : in String) return Boolean
            is (         Text'Length >= Suffix'Length
                and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);

         begin
            for Each of Dirs
            loop
               exit when Count = 3;

               declare
                  Named : constant String := to_String (Each.Name);
                  Acts  :          Boolean := False;
               begin
                  if last_Part (Named) = Member
                  then
                     declare
                        Sites : acted_Site_Vectors.Vector;
                        Kind  : Directive.acted_Kind;
                     begin
                        find_Acted (Each, Dirs, Headers, Sites, Kind);
                        Acts := (for some Acted of Sites => to_String (Acted.Filename) = Header and then Lines.contains (Acted.Line));
                     end;

                  elsif     Scope /= ""
                    and then Each.Kind in Directive.Ignore | Directive.Rename
                    and then (        Named = Scope
                              or else ends_with (Scope, "::" & Named)
                              or else ends_with (Named, "::" & Scope))
                  then
                     Acts := True;     -- Of its class.
                  end if;

                  if Acts
                  then
                     declare
                        the_Item  : constant acting_Item := new acting_Item_Record;
                        the_Label : Gtk_Label;
                     begin
                        Initialize_With_Label (the_Item, "Go to the directive: " & directive_Label (Each, Text));

                        the_Label := Gtk_Label (the_Item.Get_Child);
                        the_Label.Set_Ellipsize       (pango.Layout.Ellipsize_End);     -- A directive may be of any length.
                        the_Label.Set_Max_Width_Chars (100);

                        the_Item.Name := Each.Name;
                        the_Item.Line := Each.Line;
                        the_Item.Set_Tooltip_Text ("Select its name in the editor, to change or remove it");
                        the_Item.On_Activate (on_go_to_Directive'Access);
                        Items.append (Gtk_Menu_Item (the_Item));
                        Count := Count + 1;
                     end;
                  end if;
               end;
            end loop;

            for Each of file_Warnings (Header,   last_Line => 0)     -- Those about its declaration, which SWIG tells of at its last line.
            loop
               exit when Natural (Warnings.Length) = 3;

               if         (       Lines.contains (Each.Line)
                           or else Lines.contains (Declaration.begun_At (Each.Line, Uses)))
                 and then Coverage.unbound_Name (to_String (Each.Text)) = ""     -- Not a line of what it lacks, which is no message of swig4ada.
               then
                  Warnings.append (Each);
               end if;
            end loop;

            if         Count = 0
              and then Warnings.is_Empty
              and then is_Lost     -- Of one gained, that is no news.
            then
               add_greyed ("No directive of this file acts on " & Found,
                           "Nor is a message of the latest run about its declaration. One about its class, or about a type which it uses, "
                           & "may tell why it is " & (if Kind = Lost then "lost" else "not bound"));
            end if;
         end add_Directives;

      begin
         if        Headers.is_Empty
           or else the_Filename /= run_Filename     -- The messages are of another file than the one which is edited.
         then
            return;
         end if;

         find_Subprogram (Names, Headers, the_Site, Name);

         if Names.is_Empty
         then
            add_greyed (Subprogram & " is swig4ada's own, so no header declares it",
                        "It is a destructor, an operator or a function which must not be called, of those which swig4ada makes for a class");

         elsif the_Site.Line = 0
         then
            add_greyed ("No header which this file binds declares " & Names.first_Element,
                        "Its Ada name may not be its C++ one: a class which has an operator-> is given the functions of the class which it "
                        & "points to, and a function may be of a header which the file does not bind, as one of the C++ library");
         else
            Items.append (site_Item (to_String (Name), the_Site));
            add_Directives;
         end if;

         if not is_Lost     -- Which the spec no longer has.
         then
            add_spec_Item;
         end if;

         prepend_Warnings (Menu, Warnings);
         Menu.Prepend (Gtk_Separator_Menu_Item_New);

         for Each of reverse Items
         loop
            Menu.Prepend (Each);
         end loop;

         Menu.Show_All;
      end add_listed_Items;

      procedure add_spec_Item (Spec : in String)
      --
      -- To show the spec which the message tells of creating.
      --
      is
         Name     : constant String      := ada.Directories.simple_Name (Spec);
         the_Item : constant source_Item := new source_Item_Record;
      begin
         if Filenames.is_Readable (Spec)
         then
            gtk.Menu_Item.Initialize_With_Label (the_Item, "Show " & Name);
            the_Item.Filename := to_unbounded_String (Spec);
            the_Item.Set_Tooltip_Text ("Show " & Spec & ", which the run wrote, beside the editor, to be read");
            the_Item.On_Activate      (on_show_Source'Access);
         else
            gtk.Menu_Item.Initialize_With_Label (the_Item, Name & " is no longer there");
            the_Item.Set_Sensitive (False);
         end if;

         Menu.Prepend (Gtk_Separator_Menu_Item_New);
         Menu.Prepend (the_Item);
         Menu.Show_All;
      end add_spec_Item;

   begin
      if menu_Offset >= 0
      then   the_Messages.Get_Iter_At_Offset (Site, glib.Gint (menu_Offset));
      else   the_Messages.Get_Iter_At_Mark   (Site, the_Messages.Get_Insert);     -- The menu was asked for by a key.
      end if;

      menu_Offset := -1;

      if not the_Generator.is_Running     -- Below what is offered for the message itself, as each puts its own ahead.
      then
         declare
            the_Item  : constant Gtk_Menu_Item           := Gtk_Menu_Item_New_With_Label ("Fix all which is sure, and compile again until the binding builds (Shift+F6)");
            Separator : constant Gtk_Separator_Menu_Item := Gtk_Separator_Menu_Item_New;
         begin
            the_Item.Set_Tooltip_Text (  "Leave out what the libraries lack and what the compiler does not see, change each %import which"
                                       & " binds types empty to an %include, and clear each #error by a standard or the macros of the"
                                       & " platform, as one edit; then compile again, and so on while there is more");
            the_Item.On_Activate (on_fix_All'Access);
            Menu.Prepend (Separator);
            Menu.Prepend (the_Item);
            Separator.Show;
            the_Item .Show;
         end;
      end if;

      if        Directive.undeclared_Name (message_At (Site)) /= ""     -- Of 'Check names', which swig4ada's fixes are not for.
        or else Directive.unseen_Name     (message_At (Site)) /= ""
        or else Directive.renamed_Name    (message_At (Site)) /= ""
      then
         add_name_Fixes (message_At (Site));

      elsif Bound.lost_Name (message_At (Site)) /= ""
      then
         add_listed_Items (Bound.lost_Name (message_At (Site)),   Lost,     Names => Bound.cpp_Names (Bound.lost_Name (message_At (Site))));

      elsif Bound.gained_Name (message_At (Site)) /= ""
      then
         add_listed_Items (Bound.gained_Name (message_At (Site)), Gained,   Names => Bound.cpp_Names (Bound.gained_Name (message_At (Site))));

      elsif Coverage.unbound_Name (message_At (Site)) /= ""
      then
         add_listed_Items (Coverage.unbound_Name (message_At (Site)), Unbound,   Names => [Coverage.unbound_Name (message_At (Site))]);

      elsif created_Spec (message_At (Site)) /= ""
      then
         add_spec_Item (created_Spec (message_At (Site)));

      else
         add_Fixes (message_At (Site));
      end if;

   exception
      when E : others =>
         show_Status ("Unable to tell what may be done about the message: " & ada.Exceptions.exception_Message (E));
   end on_message_Menu;



   procedure on_Warnings_toggled (Self : access gtk.Toggle_Button.Gtk_Toggle_Button_Record'Class)
   is
      Scroll : glib.Main.G_Source_Id;
      pragma Unreferenced (Scroll);
   begin
      glib.Properties.Set_Property (progress_Tag, gtk.Text_Tag.Invisible_Property, Self.Get_Active);
      Scroll := glib.Main.Idle_Add (scroll_Messages'Access);     -- Once Gtk has laid out what is left.

      find_Soon;     -- Which passes over the matches of the lines hidden, once Gtk has laid out what is left.
   end on_Warnings_toggled;



   procedure on_Options_changed (Self : gtk.Editable.Gtk_Editable)
   --
   -- As they are typed, or set, as for another file: the check box of '-thicken' and the choice
   -- of comments are made to match them.
   --
   is
      pragma Unreferenced (Self);
   begin
      matching_Check := True;
      thicken_Check  .Set_Active (Module.has_Switch (options_Entry.Get_Text, thicken_Switch));
      comments_Choice.Set_Active (Module.Comments'Pos (Module.Comments_of (options_Entry.Get_Text)));
      matching_Check := False;

   exception
      when E : others =>
         matching_Check := False;
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Options_changed;



   procedure on_Thicken_toggled (Self : access gtk.Toggle_Button.Gtk_Toggle_Button_Record'Class)
   --
   -- Puts '-thicken' in the options, or takes it out.
   --
   is
   begin
      if not matching_Check
      then
         options_Entry.Set_Text (Module.with_Switch (options_Entry.Get_Text, thicken_Switch, On => Self.Get_Active));
      end if;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Thicken_toggled;



   procedure on_Comments_changed (Self : access gtk.Combo_Box.Gtk_Combo_Box_Record'Class)
   --
   -- Puts the switch of the comments chosen in the options ('-doxygen', '-comments'), and takes
   -- the other out, or both, of none.
   --
   is
   begin
      if         not matching_Check
        and then Self.Get_Active in 0 .. Module.Comments'Pos (Module.Comments'Last)
      then
         options_Entry.Set_Text (Module.with_Comments (options_Entry.Get_Text, Module.Comments'Val (Self.Get_Active)));
      end if;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Comments_changed;



   procedure on_Printing_toggled (Self : access gtk.Toggle_Button.Gtk_Toggle_Button_Record'Class)
   is
   begin
      saved_Options.pretty_Printing_is (Self.Get_Active);     -- For the next run, and the next time.

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Printing_toggled;



   function Printing_Tip return String
   --
   -- That of the check box of the pretty printers, which tells which the system has.
   --
   is
      ada_Program : constant String := Pretty.ada_Printer;
      c_Program   : constant String := Pretty.c_Printer (is_CPP => False);
      cpp_Program : constant String := Pretty.c_Printer (is_CPP => True);

      of_Ada      : constant String := (if ada_Program = "" then "" else "the specs and bodies by " & ada_Program);
      of_C        : constant String := (if    c_Program   = ""          then ""
                                        elsif cpp_Program = c_Program   then "the wrapper by "      & c_Program
                                        elsif cpp_Program = ""          then "the wrapper of C by " & c_Program
                                        else                                 "the wrapper of C by " & c_Program & " and of C++ by " & cpp_Program);
      Printers    : constant String := (if    of_Ada = "" then of_C
                                        elsif of_C   = "" then of_Ada
                                        else                   of_Ada & ", and " & of_C);
   begin
      if Printers = ""
      then
         return   "No pretty printer is found on the PATH: gnatpp or gnatformat, of Ada, and clang-format, astyle or GNU's indent,"
                & " of C and of C++.";
      end if;

      return   "Lay out what swig4ada writes, after each run which succeeds, and before Compile checks it: " & Printers & "."
             & " Of a large binding, it may take some seconds a run.";
   end Printing_Tip;



   procedure on_next_Warning (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      go_to_Warning (Forward => True);
      show_warned_Source;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_next_Warning;



   procedure on_previous_Warning (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      go_to_Warning (Forward => False);
      show_warned_Source;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_previous_Warning;



   procedure on_Find (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      open_Find;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Find;



   procedure on_find_Changed (Self : access gtk.Search_Entry.Gtk_Search_Entry_Record'Class)
   --
   -- A little after each key, as Gtk waits for more.
   --
   is
      pragma Unreferenced (Self);
   begin
      find_as_Typed;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_find_Changed;



   procedure on_Option_toggled (Self : access gtk.Toggle_Button.Gtk_Toggle_Button_Record'Class)
   --
   -- Of 'Match case' or of 'Whole words'.
   --
   is
      pragma Unreferenced (Self);
   begin
      find_as_Typed;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Option_toggled;



   procedure on_find_Activate (Self : access Gtk_Entry_Record'Class)
   --
   -- Return, in the find entry.
   --
   is
      pragma Unreferenced (Self);
   begin
      find_Next (Forward => True);

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_find_Activate;



   procedure on_next_Match (Self : access gtk.Search_Entry.Gtk_Search_Entry_Record'Class)
   --
   -- Ctrl+G, in the find entry.
   --
   is
      pragma Unreferenced (Self);
   begin
      find_Next (Forward => True);

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_next_Match;



   procedure on_previous_Match (Self : access gtk.Search_Entry.Gtk_Search_Entry_Record'Class)
   --
   -- Shift+Ctrl+G, in the find entry.
   --
   is
      pragma Unreferenced (Self);
   begin
      find_Next (Forward => False);

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_previous_Match;



   procedure on_find_Next (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      find_Next (Forward => True);

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_find_Next;



   procedure on_find_Previous (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      find_Next (Forward => False);

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_find_Previous;



   procedure on_Replace (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      replace_Selection;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Replace;



   procedure on_replace_All (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      replace_All;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_replace_All;



   function on_source_Press (Self  : access Gtk_Widget_Record'Class;
                             Event : in     gdk.Event.Gdk_Event_Button) return Boolean
   --
   -- Notes where the menu of the source is asked for, as Gtk does not move its cursor there.
   --
   is
      pragma Unreferenced (Self);

      use gtk.Enums;

      use type glib.Guint;

      X, Y    :         glib.Gint;
      Site    : aliased gtk.Text_Iter.Gtk_Text_Iter;
      Ignored :         Boolean;
   begin
      source_Offset := -1;

      if Event.Button = 3
      then
         source_View.Window_To_Buffer_Coords (Text_Window_Text, glib.Gint (Event.X),
                                                                glib.Gint (Event.Y), X, Y);

         Ignored       := source_View.Get_Iter_At_Location (Site'Access, X, Y);
         source_Offset := Integer (gtk.Text_Iter.Get_Offset (Site));
      end if;

      return False;     -- So that Gtk shows the menu.
   end on_source_Press;



   procedure on_Declaration (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      the_Item : line_Item_Record renames line_Item_Record (Self.all);
   begin
      go_to_Declaration (to_String (the_Item.Name), the_Item.Line);

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Declaration;



   procedure on_Back (Self : access gtk.Menu_Item.Gtk_Menu_Item_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      go_Back;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Back;



   procedure on_source_Menu (Self  : access Gtk_Text_View_Record'Class;
                             Popup : not null access Gtk_Widget_Record'Class)
   --
   -- Puts ahead of what Gtk has in the menu: the messages of the latest run which are about the
   -- line that the menu is asked for on, each with its fixes, an item which goes to the
   -- declaration of the name which it is asked for on, one which goes back from the latest, the
   -- directives which take a name, to go into the interface file at its cursor with that name,
   -- and an item which goes to each directive of the interface file which acts on the name,
   -- where it is marked. An Ada file is given but the messages, as its names are not those of
   -- the headers.
   --
   is
      pragma Unreferenced (Self);

      use
           gtk.Menu,
           gtk.Menu_Item,
           gtk.Separator_Menu_Item;

      Menu   : Gtk_Menu_Record'Class renames Gtk_Menu_Record'Class (Popup.all);
      Offset : constant Integer := source_Offset;

      Items  : array (1 .. 8) of Gtk_Menu_Item;     -- Of which five at most go to directives.
      Count  : Natural := 0;


      procedure add (the_Item : in Gtk_Menu_Item)
      is
      begin
         Count         := Count + 1;
         Items (Count) := the_Item;
      end add;


      procedure add_Warnings
      --
      -- Ahead of the rest: the first three messages which are about the line, each followed by
      -- its fixes.
      --
      is
         Line   : constant Positive := source_Line_at (Offset);
         Chosen : source_Warning_Vectors.Vector;
      begin
         for Each of source_Warnings
         loop
            if         Each.Line = Line
              and then Natural (Chosen.Length) < 3
            then
               Chosen.append (Each);
            end if;
         end loop;

         prepend_Warnings (Menu, Chosen);
         Menu.Show_All;
      end add_Warnings;


      procedure add_Directives
      --
      -- An item for each directive which acts on the name marked at the Offset, or at the cursor
      -- where that is -1, or just after it.
      --
      is
         Site  : gtk.Text_Iter.Gtk_Text_Iter;
         Here  : Natural;
         Text  : constant String                         := whole_Text (the_Text);
         Names : constant Directive.named_Vectors.Vector := Directive.Names_in (Text);
      begin
         if Offset >= 0
         then   the_Source.Get_Iter_At_Offset (Site, glib.Gint (Offset));
         else   the_Source.Get_Iter_At_Mark   (Site, the_Source.Get_Insert);
         end if;

         Here := Natural (gtk.Text_Iter.Get_Offset (Site));

         for Each of source_Marks
         loop
            exit when Count = Items'Last;

            if Here in Each.First .. Each.Last
            then
               declare
                  Index : constant Natural := Directive.nearest (Names, to_String (Each.Name), Each.Line);
               begin
                  if Index /= 0
                  then
                     declare
                        the_Item : constant acting_Item := new acting_Item_Record;
                     begin
                        Initialize_With_Label (the_Item, "Go to the directive: " & directive_Label (Names (Index), Text));

                        the_Item.Name := Each.Name;
                        the_Item.Line := Names (Index).Line;
                        the_Item.Set_Tooltip_Text ("Show the line of the interface file which acts on " & to_String (Each.Name));
                        the_Item.On_Activate      (on_go_to_Directive'Access);

                        add (Gtk_Menu_Item (the_Item));
                     end;
                  end if;
               end;
            end if;
         end loop;
      end add_Directives;

   begin
      source_Offset := -1;

      if is_Ada_File (to_String (source_Filename))
      then
         add_Warnings;
         return;
      end if;

      declare
         Raw  : constant String   := Name_in (the_Source, Offset);     -- As the header has it.
         Name : constant String   := source_Name (Offset);             -- As a directive is to name it.
         Line : constant Positive := source_Line_at (Offset);
      begin
         if         Raw /= ""
           and then not Declaration.is_Keyword (Raw)
         then
            declare
               Found : constant Natural := declaration_Line (Raw, Line);
            begin
               if Found = 0
               then
                  add (Gtk_Menu_Item_New_With_Label (Raw & " is not declared elsewhere in this file"));
                  Items (Count).Set_Sensitive (False);
               else
                  declare
                     the_Item : constant line_Item := new line_Item_Record;
                  begin
                     Initialize_With_Label (the_Item, "Go to the declaration of " & Raw & ", line" & Found'Image);

                     the_Item.Line := Found;
                     the_Item.Name := to_unbounded_String (Raw);
                     the_Item.Set_Tooltip_Text ("Show where this file declares " & Raw & ", or defines it as a macro. Alt+Left comes back.");
                     the_Item.On_Activate      (on_Declaration'Access);

                     add (Gtk_Menu_Item (the_Item));
                  end;
               end if;
            end;
         end if;

         if not source_Trail.is_Empty
         then
            declare
               Back : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Back to line" & Positive'Image (source_Line_at (source_Trail.last_Element.Cursor)));
            begin
               Back.Set_Tooltip_Text ("Where the latest declaration was gone to from (Alt+Left)");
               Back.On_Activate      (on_Back'Access);
               add (Back);
            end;
         end if;

         if Name /= ""
         then
            declare
               the_Item : constant Gtk_Menu_Item := Gtk_Menu_Item_New_With_Label ("Insert for " & Name);
            begin
               the_Item.Set_Submenu      (insert_Menu (Offset => -1, Named => True, Name => Name));
               the_Item.Set_Tooltip_Text ("Put a directive for " & Name & " into the interface file, at its cursor");
               add (the_Item);
            end;
         end if;
      end;

      add_Directives;

      if Count /= 0
      then
         Menu.Prepend (Gtk_Separator_Menu_Item_New);

         for Each in reverse 1 .. Count
         loop
            Menu.Prepend (Items (Each));
         end loop;

         Menu.Show_All;
      end if;

      add_Warnings;

   exception
      when E : others =>
         show_Status ("Unable to offer the directives: " & ada.Exceptions.exception_Message (E));
   end on_source_Menu;



   procedure on_close_Source (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      close_Source;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_close_Source;



   procedure on_close_Find (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      close_Find;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_close_Find;



   procedure zoom_to (Percent : in saved_Options.Zoom_Percent;
                      Saving  : in Boolean := True)
   --
   -- Makes the text of the editor, the source and the messages that large, in percent of that
   -- of the theme, by the style of every text view, and tells it in the status and remembers it
   -- for the next session, where Saving. Their margins are fitted to the numbers once Gtk has
   -- styled them again (on_view_Style_updated).
   --
   is
      Error : aliased glib.Error.GError;
   begin
      the_Zoom := Percent;

      if not zoom_Style.Load_From_Data ("textview { font-size:" & Percent'Image & "%; }", Error'Access)
      then
         show_Status ("Unable to zoom: " & glib.Error.Get_Message (Error));
         glib.Error.Error_Free (Error);
         return;
      end if;

      if Saving
      then
         show_Status ("The text is at" & Percent'Image & "% of its size: Ctrl++ and Ctrl+- zoom in and out, as Ctrl and the wheel do, and Ctrl+0 back.");
         saved_Options.Zoom_is (Percent);
      end if;

   exception
      when E : others =>
         show_Status ("Unable to remember the zoom: " & ada.Exceptions.exception_Message (E));
   end zoom_to;



   procedure zoom_by (Steps : in Integer)
   --
   -- Zooms in by so many steps of 10%, or out where they are fewer than none, as far as the
   -- range of the zoom goes.
   --
   is
      use saved_Options;

      Goal : constant Integer := Integer'Max (Zoom_Percent'First,
                                              Integer'Min (Zoom_Percent'Last, the_Zoom + 10 * Steps));
   begin
      if Goal = the_Zoom
      then
         show_Status ("The text is at" & Goal'Image & "% of its size, which is as far as it goes.");
      else
         zoom_to (Goal);
      end if;
   end zoom_by;



   function on_zoom_Scroll (Self  : access Gtk_Widget_Record'Class;
                            Event : in     gdk.Event.Gdk_Event_Scroll) return Boolean
   --
   -- Of the window around a view, before it scrolls: zooms in as the wheel is turned up with
   -- Ctrl held, and out as it is turned down, a step for each turn of the wheel, which a
   -- touchpad makes in fractions. True is returned then, so that the view does not also scroll.
   --
   is
      pragma Unreferenced (Self);

      use type glib.Gdouble,
               gdk.Types.Gdk_Modifier_Type;

      Steps : Integer := 0;
   begin
      if (Event.State and gdk.Types.Control_Mask) = 0
      then
         return False;
      end if;

      case Event.Direction
      is
         when gdk.Event.Scroll_Up     =>   Steps :=  1;
         when gdk.Event.Scroll_Down   =>   Steps := -1;

         when gdk.Event.Scroll_Smooth =>
            zoom_Scrolled := zoom_Scrolled - Event.Delta_Y;     -- Which is less than none as the wheel turns up.
            Steps         := Integer (glib.Gdouble'Truncation (zoom_Scrolled));
            zoom_Scrolled := zoom_Scrolled - glib.Gdouble (Steps);

         when others =>
            null;
      end case;

      if Steps /= 0
      then
         zoom_by (Steps);
      end if;

      return True;

   exception
      when E : others =>
         show_Error ("Unable to zoom: " & ada.Exceptions.exception_Message (E));
         return True;
   end on_zoom_Scroll;



   procedure on_view_Style_updated (Self : access Gtk_Widget_Record'Class)
   --
   -- Of the editor or the source, as its font changes, by the zoom or the theme: fits its margin
   -- to the numbers of its lines.
   --
   is
   begin
      fit_Numbers (Gtk_Text_View (Self));
   end on_view_Style_updated;



   procedure go_to_Line
   --
   -- Asks for a line, or a line and its column, and puts the cursor there: in the source where
   -- it had the focus last, as the find bar would search it, else in the editor. A line or a
   -- column past the last is taken for the last.
   --
   is
      use gtk.Dialog;

      use type glib.Gint;

      View     : constant Gtk_Text_View   := (if Searched = in_Source and then source_Box.Get_Visible then source_View
                                                                                                   else text_View);
      Buffer   : constant Gtk_Text_Buffer := View.Get_Buffer;
      Count    : constant glib.Gint       := Buffer.Get_Line_Count;
      Dialog   :          Gtk_Dialog;
      Number   :          Gtk_Entry;
      Response :          Gtk_Response_Type;
      Ignored  :          Gtk_Widget;
   begin
      Gtk_New (Dialog, "Go to line", front_Window, Modal);
      Ignored := Dialog.Add_Button ("Cancel", Gtk_Response_Cancel);
      Ignored := Dialog.Add_Button ("Go",     Gtk_Response_Accept);
      Dialog.Set_Default_Response (Gtk_Response_Accept);

      Gtk_New (Number);
      Number.Set_Activates_Default (True);
      Number.Set_Placeholder_Text ("A line of 1 to " & ada.Strings.fixed.trim (Count'Image, ada.Strings.Left) & ", or line:column");
      Number.Set_Width_Chars (30);
      Dialog.Get_Content_Area.Pack_Start (Number, Expand => False, Padding => 6);
      Dialog.Show_All;

      Response := Dialog.Run;

      declare
         Text : constant String          := Number.Get_Text;
         Goal : constant Search.Position := Search.Position_of (Text);
      begin
         Dialog.Destroy;

         if Response /= Gtk_Response_Accept
         then
            return;
         end if;

         if Goal.Line = 0
         then
            show_Status ("'" & Text & "' is neither a line nor a line and its column, as 120 or 120:5.");
            return;
         end if;

         put_Cursor (View, Goal);
         View.Grab_Focus;

         show_Status (if Goal.Line > Natural (Count) then "There are only" & Count'Image & " lines, so the cursor is on the last."
                                                     else "");
      end;
   end go_to_Line;



   -----------
   --- Outline
   --

   outline_Headings : Syntax.heading_Vectors.Vector;            -- Those of the interface file as the outline was asked for,
   outline_Store    : gtk.List_Store.Gtk_List_Store;            -- the rows of those which the filter keeps, of their lines, columns and texts,
   outline_List     : gtk.Tree_View.Gtk_Tree_View;              -- the list which shows them,
   outline_Filter   : gtk.Search_Entry.Gtk_Search_Entry;        -- what is typed to keep those which have it,
   outline_Dialog   : gtk.Dialog.Gtk_Dialog;                    -- and the dialog which holds them.


   procedure select_Row (Row : in gtk.Tree_Model.Gtk_Tree_Iter)
   --
   -- Of the outline, which is scrolled to it.
   --
   is
      Path : constant gtk.Tree_Model.Gtk_Tree_Path := outline_Store.Get_Path (Row);
   begin
      outline_List.Get_Selection.Select_Iter (Row);
      outline_List.Scroll_To_Cell (Path, null, Use_Align => False,
                                               Row_Align => 0.0,
                                               Col_Align => 0.0);
      gtk.Tree_Model.Path_Free (Path);
   end select_Row;



   procedure fill_Outline
   --
   -- With the headings which have what the filter holds, as the case may be, and selects the
   -- first of them; or with all of them, where it holds nothing, and selects that which the
   -- editor's cursor is under: the last which begins on its line or ahead of it.
   --
   is
      use ada.Characters.handling,
          gtk.Tree_Model;

      use type glib.Gint;

      Wanted : constant String := to_Lower (outline_Filter.Get_Text);
      Cursor :          gtk.Text_Iter.Gtk_Text_Iter;
      Row    :          Gtk_Tree_Iter;
      Chosen :          Gtk_Tree_Iter := Null_Iter;
   begin
      the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);
      outline_Store.Clear;

      for Each of outline_Headings
      loop
         if        Wanted = ""
           or else ada.Strings.fixed.Index (to_Lower (to_String (Each.Text)), Wanted) /= 0
         then
            outline_Store.Append (Row);
            outline_Store.Set    (Row, 0, glib.Gint (Each.Line));
            outline_Store.Set    (Row, 1, glib.Gint (Each.Column));
            outline_Store.Set    (Row, 2, to_String (Each.Text));

            if        Chosen = Null_Iter
              or else (    Wanted = ""
                       and glib.Gint (Each.Line) <= gtk.Text_Iter.Get_Line (Cursor) + 1)
            then
               Chosen := Row;
            end if;
         end if;
      end loop;

      if Chosen /= Null_Iter
      then
         select_Row (Chosen);
      end if;
   end fill_Outline;



   procedure on_outline_Changed (Self : access gtk.Search_Entry.Gtk_Search_Entry_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      fill_Outline;

   exception
      when E : others =>
         show_Error ("Unable to list the outline." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end on_outline_Changed;



   procedure on_outline_Stop (Self : access gtk.Search_Entry.Gtk_Search_Entry_Record'Class)
   --
   -- Of Escape, which the filter would take, rather than the dialog.
   --
   is
      pragma Unreferenced (Self);
   begin
      outline_Dialog.Response (gtk.Dialog.Gtk_Response_Cancel);
   end on_outline_Stop;



   procedure on_outline_Activate (Self : access Gtk_Entry_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      outline_Dialog.Response (gtk.Dialog.Gtk_Response_Accept);
   end on_outline_Activate;



   procedure on_outline_Row (Self   : access gtk.Tree_View.Gtk_Tree_View_Record'Class;
                             Path   : gtk.Tree_Model.Gtk_Tree_Path;
                             Column : not null access gtk.Tree_View_Column.Gtk_Tree_View_Column_Record'Class)
   --
   -- Of a double click, or Return in the list.
   --
   is
      pragma Unreferenced (Self, Path, Column);
   begin
      outline_Dialog.Response (gtk.Dialog.Gtk_Response_Accept);
   end on_outline_Row;



   function on_outline_Key (Self  : access Gtk_Widget_Record'Class;
                            Event : in     gdk.Event.Gdk_Event_Key) return Boolean
   --
   -- Of the filter, whose Up and Down move the selection in the list, so that the hands need not
   -- leave the keys.
   --
   is
      pragma Unreferenced (Self);

      use gdk.Types.Keysyms,
          gtk.Tree_Model;

      Model : Gtk_Tree_Model;
      Row   : Gtk_Tree_Iter;
   begin
      if Event.Keyval not in GDK_Up | GDK_Down | GDK_KP_Up | GDK_KP_Down
      then
         return False;
      end if;

      outline_List.Get_Selection.Get_Selected (Model, Row);

      if Row /= Null_Iter
      then
         if Event.Keyval in GDK_Up | GDK_KP_Up
         then   Previous (Model, Row);
         else   Next     (Model, Row);
         end if;

         if Row /= Null_Iter     -- Not past the first or the last.
         then
            select_Row (Row);
         end if;
      end if;

      return True;
   end on_outline_Key;



   procedure show_Outline
   --
   -- Of Ctrl+R: lists the headings of the interface file as it is edited (Syntax.Outline_of),
   -- each by its line, with an entry above which keeps those which have what is typed in it,
   -- and puts the editor's cursor at that which is chosen, by Return or a double click.
   --
   is
      use gtk.Dialog,
          gtk.Tree_Model;

      Scroller      : gtk.Scrolled_Window.Gtk_Scrolled_Window;
      Column        : gtk.Tree_View_Column.Gtk_Tree_View_Column;
      Render        : gtk.Cell_Renderer_Text.Gtk_Cell_Renderer_Text;
      Response      : Gtk_Response_Type;
      Ignored       : Gtk_Widget;
      Ignored_Count : glib.Gint;
   begin
      outline_Headings := Syntax.Outline_of (whole_Text (the_Text));

      if outline_Headings.is_Empty
      then
         show_Status ("No line of this file begins with a directive to go to.");
         return;
      end if;

      Gtk_New (outline_Dialog, "Outline", front_Window, Modal);
      Ignored := outline_Dialog.Add_Button ("Cancel", Gtk_Response_Cancel);
      Ignored := outline_Dialog.Add_Button ("Go",     Gtk_Response_Accept);
      outline_Dialog.Set_Default_Size (700, 600);

      gtk.Search_Entry.Gtk_New (outline_Filter);
      outline_Filter.Set_Placeholder_Text ("Keep those which have ...");
      outline_Filter.On_Search_Changed    (on_outline_Changed 'Access);
      outline_Filter.On_Stop_Search       (on_outline_Stop    'Access);
      outline_Filter.On_Activate          (on_outline_Activate'Access);
      outline_Filter.On_Key_Press_Event   (on_outline_Key     'Access);

      gtk.List_Store.Gtk_New (outline_Store, [glib.GType_Int, glib.GType_Int, glib.GType_String]);     -- The line, the column and the text.
      gtk.Tree_View.Gtk_New  (outline_List, gtk.List_Store."+" (outline_Store));
      outline_List.Set_Enable_Search (False);     -- What is typed goes to the filter.
      outline_List.On_Row_Activated  (on_outline_Row'Access);

      gtk.Tree_View_Column.Gtk_New      (Column);
      gtk.Cell_Renderer_Text.Gtk_New    (Render);
      Render.Set_Alignment (Xalign => 1.0, Yalign => 0.5);
      Column.Set_Title     ("Line");
      Column.Pack_Start    (Render, Expand => False);
      Column.Add_Attribute (Render, "text", 0);
      Ignored_Count := outline_List.Append_Column (Column);

      gtk.Tree_View_Column.Gtk_New      (Column);
      gtk.Cell_Renderer_Text.Gtk_New    (Render);
      glib.Properties.Set_Property (Render, gtk.Cell_Renderer_Text.Family_Property, "Monospace");     -- As the editor's.
      Column.Set_Title     ("Directive");
      Column.Pack_Start    (Render, Expand => True);
      Column.Add_Attribute (Render, "text", 2);
      Ignored_Count := outline_List.Append_Column (Column);

      gtk.Scrolled_Window.Gtk_New (Scroller);
      Scroller.Add (outline_List);

      outline_Dialog.Get_Content_Area.Pack_Start (outline_Filter, Expand => False, Padding => 6);
      outline_Dialog.Get_Content_Area.Pack_Start (Scroller,       Expand => True);
      outline_Dialog.Show_All;

      fill_Outline;
      outline_Filter.Grab_Focus;

      Response := outline_Dialog.Run;

      if Response = Gtk_Response_Accept
      then
         declare
            Model : Gtk_Tree_Model;
            Row   : Gtk_Tree_Iter;
         begin
            outline_List.Get_Selection.Get_Selected (Model, Row);

            if Row /= Null_Iter
            then
               put_Cursor (text_View, (Line   => Natural (Get_Int (Model, Row, 0)),
                                       Column => Natural (Get_Int (Model, Row, 1))));
            end if;
         end;
      end if;

      outline_Dialog.Destroy;
      text_View.Grab_Focus;
   end show_Outline;



   ----------------------
   --- Keyboard shortcuts
   --

   shortcuts_Dialog : gtk.Dialog.Gtk_Dialog;     -- That which lists them, while it is open.



   procedure on_shortcuts_Response (Self        : access gtk.Dialog.Gtk_Dialog_Record'Class;
                                    Response_Id : in     gtk.Dialog.Gtk_Response_Type)
   --
   -- Of Close, of Escape and of the window manager's close, each of which closes the list.
   --
   is
      pragma Unreferenced (Response_Id);
   begin
      Self.Destroy;
      shortcuts_Dialog := null;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_shortcuts_Response;



   procedure show_Shortcuts
   --
   -- Of F1: lists the keys which do something here, by what they act on, with what each does.
   -- It is not modal, so that it may be kept open beside the window while the user works, and
   -- F1 brings it to the front again.
   --
   is
      use gtk.Dialog;

      Store         : gtk.List_Store.Gtk_List_Store;
      List          : gtk.Tree_View.Gtk_Tree_View;
      Scroller      : gtk.Scrolled_Window.Gtk_Scrolled_Window;
      Column        : gtk.Tree_View_Column.Gtk_Tree_View_Column;
      Render        : gtk.Cell_Renderer_Text.Gtk_Cell_Renderer_Text;
      Ignored       : Gtk_Widget;
      Ignored_Count : glib.Gint;
      Headed        : Boolean := False;     -- Whether a heading has been added.


      procedure add (Keys : in String;   Does : in String)
      is
         Row : gtk.Tree_Model.Gtk_Tree_Iter;
      begin
         Store.Append (Row);
         Store.Set    (Row, 0, Keys);
         Store.Set    (Row, 1, Does);
      end add;


      procedure heading (Text : in String)     -- In bold, and below a blank line, but for the first.
      is
      begin
         add ((if Headed then [ada.Characters.latin_1.LF] else "") & "<b>" & glib.Convert.Escape_Text (Text) & "</b>", "");
         Headed := True;
      end heading;


      procedure key (Keys : in String;   Does : in String)
      is
      begin
         add (glib.Convert.Escape_Text (Keys), Does);
      end key;

   begin
      if shortcuts_Dialog /= null
      then
         shortcuts_Dialog.Present;
         return;
      end if;

      gtk.List_Store.Gtk_New (Store, [glib.GType_String, glib.GType_String]);     -- The keys, as markup, and what they do.

      heading ("Files");
      key ("Ctrl+N",                  "Start an interface file");
      key ("Shift+Ctrl+N",            "Draft an interface file from the headers of a library");
      key ("Ctrl+O",                  "Open an interface file");
      key ("Shift+Ctrl+O",            "Open one which was opened or saved here before");
      key ("Ctrl+S",                  "Write the interface file");
      key ("Shift+Ctrl+S",            "Write it under another name");

      heading ("The editor");
      key ("Ctrl+Z",                  "Undo the latest edit");
      key ("Shift+Ctrl+Z, Ctrl+Y",    "Redo the edit undone");
      key ("Ctrl+I",                  "Put a directive in at the cursor, with the name which it is on");
      key ("Ctrl+Space",              "List the names of the headers which may be what has been typed");
      key ("Ctrl+/",                  "Put the lines of the selection, or of the cursor, in a comment, or out of one");
      key ("Alt+Up, Alt+Down",        "Move those lines up or down");
      key ("Return",                  "Begin the new line with the indentation of the one before");
      key ("Ctrl+X, Ctrl+C, Ctrl+V",  "Cut, copy and paste");
      key ("Ctrl+A",                  "Select all");
      key ("Shift+F10, Menu",         "The menu of the editor, the source or the messages, at the cursor");

      heading ("The list of names");
      key ("Up, Down",                "Move in the list");
      key ("Page Up, Page Down",      "Move ten names");
      key ("Return, Tab",             "Put in the name chosen");
      key ("Escape",                  "Close the list");

      heading ("Finding");
      key ("Ctrl+F",                  "Find, and replace, in the editor, the source or the messages, whichever had the focus last");
      key ("F3",                      "Go to the next match, as Return does in the find bar");
      key ("Shift+F3",                "Go to the match before");
      key ("Escape",                  "Close the find bar");

      heading ("Going");
      key ("Ctrl+L",                  "Go to a line, or line:column, of the source where it had the focus last, else of the editor");
      key ("Ctrl+R",                  "Go to a heading of the outline of the interface file");
      key ("Ctrl+]",                  "Go to the bracket which pairs with that at the cursor");
      key ("F8, Shift+F8",            "Go to the next warning, or to the one before");
      key ("F12, Shift+F12",          "Show beside the editor the next place, or the one before, which the directive at the cursor acts on");
      key ("Alt+Left",                "Go back from the declaration which the source was taken to");
      key ("Escape",                  "Close the source, where it has the focus");

      heading ("Running");
      key ("F5",                      "Save the interface file and run swig4ada on it");
      key ("F6",                      "Generate, then compile the binding and link it with the libraries");
      key ("Shift+F6",                "Fix all which is sure, and compile again, round after round, until the binding builds");
      key ("F7",                      "List the names of the directives which no header declares");

      heading ("The view");
      key ("Ctrl++, Ctrl+=",          "Zoom in");
      key ("Ctrl+-",                  "Zoom out");
      key ("Ctrl+0",                  "Back to the size of the theme's text");
      key ("Ctrl+wheel",              "Zoom in or out");
      key ("F1",                      "This list");

      gtk.Tree_View.Gtk_New (List, gtk.List_Store."+" (Store));
      List.Set_Headers_Visible (False);
      List.Set_Enable_Search   (False);
      List.Get_Selection.Set_Mode (gtk.Enums.Selection_None);

      gtk.Tree_View_Column.Gtk_New   (Column);
      gtk.Cell_Renderer_Text.Gtk_New (Render);
      Column.Pack_Start    (Render, Expand => False);
      Column.Add_Attribute (Render, "markup", 0);
      Ignored_Count := List.Append_Column (Column);

      gtk.Tree_View_Column.Gtk_New   (Column);
      gtk.Cell_Renderer_Text.Gtk_New (Render);
      Column.Pack_Start    (Render, Expand => True);
      Column.Add_Attribute (Render, "text", 1);
      Ignored_Count := List.Append_Column (Column);

      gtk.Scrolled_Window.Gtk_New (Scroller);
      Scroller.Set_Policy (gtk.Enums.Policy_Never, gtk.Enums.Policy_Automatic);
      Scroller.Add (List);

      Gtk_New (shortcuts_Dialog, "Keyboard shortcuts", front_Window, Destroy_With_Parent);
      Ignored := shortcuts_Dialog.Add_Button ("Close", Gtk_Response_Close);
      shortcuts_Dialog.Set_Default_Size (800, 760);
      shortcuts_Dialog.On_Response (on_shortcuts_Response'Access);

      shortcuts_Dialog.Get_Content_Area.Pack_Start (Scroller, Expand => True);
      shortcuts_Dialog.Show_All;
   end show_Shortcuts;



   procedure on_Shortcuts (Self : access Gtk_Button_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      show_Shortcuts;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
   end on_Shortcuts;



   procedure break_Line
   --
   -- Of Return in the editor: puts a line end in place of the selection, or at the cursor, as
   -- Gtk would, and begins the new line with the blanks and tabs which that of the cursor
   -- begins with, up to the cursor (Syntax.Indentation), as one edit.
   --
   is
      use gtk.Text_Iter;

      Cursor     : Gtk_Text_Iter;
      line_Start : Gtk_Text_Iter;
      Ignored    : Boolean;
   begin
      the_Text.Begin_User_Action;
      Ignored := the_Text.Delete_Selection (Interactive => True, Default_Editable => True);

      the_Text.Get_Iter_At_Mark (Cursor, the_Text.Get_Insert);
      line_Start := Cursor;
      Set_Line_Offset (line_Start, 0);

      the_Text.Insert_At_Cursor (ada.Characters.latin_1.LF & Syntax.Indentation (the_Text.Get_Text (line_Start, Cursor, Include_Hidden_Chars => True)));
      the_Text.End_User_Action;

      text_View.Scroll_Mark_Onscreen (the_Text.Get_Insert);
   end break_Line;



   function on_Key_pressed (Self  : access Gtk_Widget_Record'Class;
                            Event : in     gdk.Event.Gdk_Event_Key) return Boolean
   --
   -- Of the window, before the widget which has the focus is given the key. While the list of
   -- names is shown, its Up, Down, Page Up and Page Down move in it, Return and Tab put in that
   -- chosen, and Escape closes it. F3 and Shift+F3 go to the next match and to the one before,
   -- wherever the focus is, as F12 and Shift+F12 go to what the directive at the editor's cursor
   -- acts on. Escape closes the find bar, else the source, where that has the focus. Alt+Left
   -- goes back from the declaration which the source was taken to. Ctrl+/ puts lines of the
   -- editor in a comment, or out of one, rather than select all, as Gtk would. Ctrl+Space lists
   -- the names which may be what has been typed. Ctrl+L goes to a line, Ctrl+R to one of the
   -- outline, and Ctrl+] to the bracket which that at the cursor pairs with. Ctrl++ (or Ctrl+=)
   -- and Ctrl+- zoom in and out, and Ctrl+0 back to the size of the theme. Return in the editor
   -- keeps the indentation of the line, once the input method has had the key, as it may be
   -- composing. Alt+Up and Alt+Down move the lines of the editor's selection, or that of its
   -- cursor. True is returned when the key is dealt with.
   --
   is
      pragma Unreferenced (Self);

      use
           gdk.Types,
           gdk.Types.Keysyms;

      Shifted : constant Boolean := (Event.State and Shift_Mask) /= 0;
      Alt     : constant Boolean := (Event.State and Mod1_Mask)  /= 0;
   begin
      if         completion_Shown
        and then (Event.State and (Control_Mask or Mod1_Mask)) = 0
      then
         if Event.Keyval in GDK_Up | GDK_KP_Up | GDK_Down | GDK_KP_Down
         then
            move_Completion (Up => Event.Keyval in GDK_Up | GDK_KP_Up);
            return True;

         elsif Event.Keyval in GDK_Page_Up | GDK_KP_Page_Up | GDK_Page_Down | GDK_KP_Page_Down
         then
            move_Completion (Up   => Event.Keyval in GDK_Page_Up | GDK_KP_Page_Up,
                             Rows => 10);
            return True;

         elsif Event.Keyval in GDK_Return | GDK_KP_Enter | GDK_Tab
         then
            accept_Completion;
            return True;

         elsif Event.Keyval = GDK_Escape
         then
            hide_Completion;
            return True;
         end if;
      end if;

      if Event.Keyval = GDK_F3
      then
         find_Next (Forward => not Shifted);
         return True;

      elsif Event.Keyval = GDK_F12
      then
         show_Acted (Forward => not Shifted);
         return True;

      elsif    Event.Keyval = GDK_F6
        and then Shifted
      then
         fix_All;
         return True;

      elsif    Event.Keyval in GDK_LC_l | GDK_L
        and then (Event.State and Control_Mask) /= 0
      then
         go_to_Line;
         return True;

      elsif    Event.Keyval in GDK_LC_r | GDK_R
        and then (Event.State and Control_Mask) /= 0
      then
         show_Outline;
         return True;

      elsif    Event.Keyval = GDK_space
        and then (Event.State and Control_Mask) /= 0
        and then text_View.Has_Focus
      then
         show_Completion;
         return True;

      elsif    Event.Keyval = GDK_bracketright
        and then (Event.State and Control_Mask) /= 0
        and then (text_View.Has_Focus or source_View.Has_Focus)
      then
         go_to_Bracket;
         return True;

      elsif    Event.Keyval in GDK_plus | GDK_equal | GDK_KP_Add
        and then (Event.State and Control_Mask) /= 0
      then
         zoom_by (1);
         return True;

      elsif    Event.Keyval in GDK_minus | GDK_underscore | GDK_KP_Subtract
        and then (Event.State and Control_Mask) /= 0
      then
         zoom_by (-1);
         return True;

      elsif    Event.Keyval in GDK_0 | GDK_KP_0
        and then (Event.State and Control_Mask) /= 0
      then
         zoom_to (100);
         return True;

      elsif    Event.Keyval in GDK_Up | GDK_Down | GDK_KP_Up | GDK_KP_Down
        and then Alt
        and then (Event.State and Control_Mask) = 0
        and then text_View.Has_Focus
      then
         move_Lines (Up => Event.Keyval in GDK_Up | GDK_KP_Up);
         return True;

      elsif    Event.Keyval in GDK_Return | GDK_KP_Enter
        and then (Event.State and (Control_Mask or Mod1_Mask)) = 0
        and then text_View.Has_Focus
      then
         if not text_View.Im_Context_Filter_Keypress (Event)
         then
            break_Line;
         end if;

         return True;

      elsif    Event.Keyval in GDK_slash | GDK_KP_Divide
        and then (Event.State and Control_Mask) /= 0
        and then text_View.Has_Focus
      then
         toggle_Comments;
         return True;

      elsif    Event.Keyval in GDK_Left | GDK_KP_Left
        and then Alt
        and then source_View.Has_Focus
        and then not source_Trail.is_Empty
      then
         go_Back;
         return True;

      elsif    Event.Keyval = GDK_Escape
        and then find_Bar.Get_Visible     -- First, as it may search the source,
      then
         close_Find;
         return True;

      elsif    Event.Keyval = GDK_Escape
        and then source_View.Has_Focus    -- which is closed by a second.
      then
         close_Source;
         return True;
      end if;

      return False;

   exception
      when E : others =>
         show_Error (ada.Exceptions.exception_Message (E));
         return True;
   end on_Key_pressed;



   function recalled_Layout return saved_Options.Layout
   --
   -- That of the window when it was last closed, or none where it can not be read, so that the
   -- window opens as it would at first.
   --
   is
   begin
      return saved_Options.Window_Layout;

   exception
      when others =>
         return (others => <>);
   end recalled_Layout;



   normal_Width  : Natural := 0;     -- The size of the window while it was last not maximized, or 0 where it is not known.
   normal_Height : Natural := 0;



   procedure on_window_Size (Self       : access Gtk_Widget_Record'Class;
                             Allocation : in     gtk.Widget.Gtk_Allocation)
   --
   -- Keeps the size of the window while it is not maximized, as that to come back to. It is
   -- asked of the window, as the allocation may have room for the shadow of its border.
   --
   is
      pragma Unreferenced (Self, Allocation);
      Width  : glib.Gint;
      Height : glib.Gint;
   begin
      if not the_Window.Is_Maximized
      then
         the_Window.Get_Size (Width, Height);
         normal_Width  := Natural (Width);
         normal_Height := Natural (Height);
      end if;
   end on_window_Size;



   procedure remember_Layout
   --
   -- Keeps the size of the window, as it was while not maximized, whether it is maximized, and
   -- where its dividers are, for the next time that it is opened.
   --
   is
   begin
      if source_Box.Get_Visible
      then
         source_Part := part_of (source_Panes.Get_Position, source_Panes.Get_Allocated_Width);
      end if;

      saved_Options.Window_Layout_is ((Width     => normal_Width,
                                       Height    => normal_Height,
                                       Maximized => the_Window.Is_Maximized,
                                       Messages  => part_of (messages_Panes.Get_Position, messages_Panes.Get_Allocated_Height),
                                       Source    => source_Part));

   exception
      when E : others =>
         show_Error ("Unable to remember the size of the window." & ada.Characters.latin_1.LF & ada.Exceptions.exception_Message (E));
   end remember_Layout;



   procedure on_messages_Map (Self : access Gtk_Widget_Record'Class)
   --
   -- Puts the divider of the messages where it was left, once, as the panes have their first
   -- size by then. Should the window be maximized after, Gtk keeps it in proportion, as both
   -- panes grow.
   --
   is
      pragma Unreferenced (Self);
      use type saved_Options.Fraction;
   begin
      if messages_Part > 0.0
      then
         messages_Panes.Set_Position (glib.Gint (Float (messages_Part) * Float (messages_Panes.Get_Allocated_Height)));
         messages_Part := 0.0;
      end if;
   end on_messages_Map;



   function on_Delete_event (Self  : access Gtk_Widget_Record'Class;
                             Event : in     gdk.Event.Gdk_Event) return Boolean
   is
      pragma Unreferenced (Self, Event);
   begin
      if not may_discard_Edits
      then
         return True;     -- Stops the close.
      end if;

      remember_Options;
      remember_Layout;
      return False;
   end on_Delete_event;



   procedure on_Destroy (Self : access Gtk_Widget_Record'Class)
   is
      pragma Unreferenced (Self);
   begin
      the_Generator.stop;
      rid_check_Folder;
      gtk.Main.Main_Quit;
   end on_Destroy;



   ---------
   --- Forge
   --

   procedure open (Filename : in String := "")
   is
      use
           gtk.Accel_Group,
           gtk.Enums,
           gtk.Paned,
           gtk.Scrolled_Window,

           gdk.Types,
           gdk.Types.Keysyms;

      use type glib.Guint;

      Accelerators : Gtk_Accel_Group;

      Column       : Gtk_Box;
      tool_Bar     : Gtk_Box;
      entry_Bar    : Gtk_Box;     -- Under the tool bar, for the options and the libraries.
      editor_Box   : Gtk_Box;     -- The find bar, over the editor and the source beside it.
      the_Layout   : constant saved_Options.Layout := recalled_Layout;
      Footer       : Gtk_Box;
      disk_Ticker  : glib.Main.G_Source_Id;
      pragma Unreferenced (disk_Ticker);


      procedure add_Button (Button : out Gtk_Button;   Label : in String;
                                                       Call  : in Cb_Gtk_Button_Void;
                                                       Tip   : in String;
                                                       Into  : in Gtk_Box := tool_Bar)
      is
      begin
         Gtk_New (Button, Label);
         Button.Set_Tooltip_Text (Tip);
         Button.On_Clicked (Call);

         Into.Pack_Start (Button, Expand => False);
      end add_Button;


      procedure add_Key (Button : in Gtk_Button;   Key       : in Gdk_Key_Type;
                                                   Modifiers : in Gdk_Modifier_Type)
      is
      begin
         Button.Add_Accelerator (Signal_Clicked, Accelerators, Key, Modifiers, Accel_Visible);
      end add_Key;


      function scrolled (View : in Gtk_Text_View) return Gtk_Scrolled_Window
      is
         Scroller : Gtk_Scrolled_Window;
      begin
         View.Set_Monospace   (True);
         View.Set_Left_Margin (4);

         Gtk_New (Scroller);
         Scroller.Set_Policy (Policy_Automatic, Policy_Automatic);
         Scroller.Add (View);
         Scroller.On_Scroll_Event (on_zoom_Scroll'Access);     -- Ahead of the scroll, which its own handler makes.

         return Scroller;
      end scrolled;

   begin
      Gtk_New (the_Window);
      front_Window := the_Window;

      the_Window.Set_Default_Size ((if the_Layout.Width  > 0 then glib.Gint (the_Layout.Width)  else 1200),     -- As it was left.
                                   (if the_Layout.Height > 0 then glib.Gint (the_Layout.Height) else  760));

      if the_Layout.Maximized
      then
         the_Window.Maximize;
      end if;

      normal_Width  := the_Layout.Width;      -- Until the window is given a size of its own.
      normal_Height := the_Layout.Height;
      messages_Part := the_Layout.Messages;
      source_Part   := the_Layout.Source;

      the_Window.On_Delete_Event    (on_Delete_event'Access);
      the_Window.On_Size_Allocate   (on_window_Size 'Access, After => True);
      the_Window.On_Destroy         (on_Destroy     'Access);
      the_Window.On_Key_Press_Event (on_Key_pressed 'Access);

      Gtk_New (Accelerators);
      the_Window.Add_Accel_Group (Accelerators);

      Gtk_New (Column,         Orientation_Vertical,   Spacing =>  0);
      Gtk_New (tool_Bar,       Orientation_Horizontal, Spacing =>  4);
      Gtk_New (entry_Bar,      Orientation_Horizontal, Spacing =>  4);
      Gtk_New (messages_Panes, Orientation_Vertical);
      Gtk_New (Footer,         Orientation_Horizontal, Spacing => 12);

      tool_Bar .Set_Border_Width (4);
      entry_Bar.Set_Border_Width (4);
      Footer   .Set_Border_Width (4);


      -- The tool bar.
      --
      declare
         new_Button     : Gtk_Button;
         draft_Button   : Gtk_Button;
         open_Button    : Gtk_Button;
         save_Button    : Gtk_Button;
         save_as_Button : Gtk_Button;
         find_Button    : Gtk_Button;
         keys_Button    : Gtk_Button;
      begin
         add_Button (new_Button,      "New",              on_New     'Access, "Start an interface file (Ctrl+N)");
         add_Button (draft_Button,    "New from headers", on_Draft   'Access, "Draft an interface file from the headers of a library (Shift+Ctrl+N)");
         add_Button (open_Button,     "Open",             on_Open    'Access, "Open an interface file (Ctrl+O)");

         gtk.Menu_Button.Gtk_New (recent_Button);
         recent_Button.Set_Tooltip_Text ("Open an interface file which was opened or saved here before (Shift+Ctrl+O)");
         recent_Button.Add_Accelerator  (Signal_Clicked, Accelerators, GDK_LC_o, Control_Mask or Shift_Mask, Accel_Visible);
         tool_Bar.Pack_Start (recent_Button, Expand => False);
         fill_Recent;
         add_Button (save_Button,     "Save",             on_Save    'Access, "Write the interface file (Ctrl+S)");
         add_Button (save_as_Button,  "Save as",          on_save_As 'Access, "Write the interface file under another name (Shift+Ctrl+S)");
         add_Button (undo_Button,     "Undo",             on_Undo    'Access, "Undo the latest edit (Ctrl+Z)");
         add_Button (redo_Button,     "Redo",             on_Redo    'Access, "Redo the edit undone (Shift+Ctrl+Z, or Ctrl+Y)");
         add_Button (find_Button,     "Find",             on_Find    'Access, "Find, and replace, in the interface file (Ctrl+F)");
         declare
            insert_Button : gtk.Menu_Button.Gtk_Menu_Button;
         begin
            gtk.Menu_Button.Gtk_New (insert_Button);
            insert_Button.Set_Label        ("Insert");
            insert_Button.Set_Tooltip_Text ("Put a directive in at the cursor, with the name which it is on (Ctrl+I)");
            insert_Button.Set_Popup        (insert_Menu (Offset => -1));
            insert_Button.Add_Accelerator  (Signal_Clicked, Accelerators, GDK_LC_i, Control_Mask, Accel_Visible);

            tool_Bar.Pack_Start (insert_Button, Expand => False);
         end;

         add_Button (generate_Button, "Generate",         on_Generate'Access, "Save the interface file and run swig4ada on it (F5)");
         add_Button (compile_Button,  "Compile",          on_Compile 'Access, "Generate the binding, compile its wrapper and its specs, and link the wrapper with the libraries, to check that they build (F6)");
         add_Button (check_Button,    "Check names",      on_Check   'Access, "List the names of %ignore, %rename, %warnfilter, %feature and %newobject which no header that the interface file binds declares, as a directive for them does nothing (F7)");

         Gtk_New_From_Icon_Name (keys_Button, "preferences-desktop-keyboard-shortcuts-symbolic", gtk.Enums.Icon_Size_Button);     -- As narrow as that of the recent files.
         keys_Button.Set_Tooltip_Text ("List the keyboard shortcuts (F1)");
         keys_Button.On_Clicked (on_Shortcuts'Access);
         tool_Bar.Pack_Start (keys_Button, Expand => False);

         add_Key (new_Button,      GDK_LC_n, Control_Mask);
         add_Key (draft_Button,    GDK_LC_n, Control_Mask or Shift_Mask);
         add_Key (open_Button,     GDK_LC_o, Control_Mask);
         add_Key (save_Button,     GDK_LC_s, Control_Mask);
         add_Key (save_as_Button,  GDK_LC_s, Control_Mask or Shift_Mask);
         add_Key (undo_Button,     GDK_LC_z, Control_Mask);
         add_Key (redo_Button,     GDK_LC_z, Control_Mask or Shift_Mask);
         add_Key (redo_Button,     GDK_LC_y, Control_Mask);
         add_Key (find_Button,     GDK_LC_f, Control_Mask);
         add_Key (generate_Button, GDK_F5,   0);
         add_Key (compile_Button,  GDK_F6,   0);
         add_Key (check_Button,    GDK_F7,   0);
         add_Key (keys_Button,     GDK_F1,   0);
      end;


      -- The options, and the libraries.
      --
      declare
         options_Label   : Gtk_Label;
         libraries_Label : Gtk_Label;
      begin
         Gtk_New (options_Label,   "Options");
         Gtk_New (libraries_Label, "Libraries");

         Gtk_New (options_Entry);
         options_Entry.Set_Placeholder_Text ("-c++ -I../include");
         options_Entry.Set_Tooltip_Text     ("Options for swig4ada, beside -ada. A relative path is taken from the folder of the interface file.");
         gtk.Editable.On_Changed (+options_Entry, on_Options_changed'Access);

         gtk.Check_Button.Gtk_New (thicken_Check, "Thicken");
         thicken_Check.Set_Tooltip_Text (  "Generate with -thicken: each subprogram which takes or returns a string of C or of C++"
                                         & " is given a form which takes and returns a string of Ada (String, Wide_String or"
                                         & " Wide_Wide_String), and a package of the strings of its constants and members"
                                         & " (Text), for which swig4ada writes package bodies. It puts -thicken in the options,"
                                         & " or takes it out.");
         thicken_Check.On_Toggled (on_Thicken_toggled'Access);

         gtk.Combo_Box_Text.Gtk_New (comments_Choice);
         comments_Choice.Append_Text ("No comments");          -- Of each of Module.Comments, in its order.
         comments_Choice.Append_Text ("Doxygen comments");
         comments_Choice.Append_Text ("All comments");
         comments_Choice.Set_Active  (Module.Comments'Pos (Module.no_Comments));
         comments_Choice.Set_Tooltip_Text (  "Which comments of the headers swig4ada writes ahead of the declarations of the specs:"
                                           & " none; those which Doxygen reads (/** */, ///), with -doxygen; or plain ones"
                                           & " (/* */, //) too, by where they stand, with -comments. It puts the option in the"
                                           & " options, or takes it out.");
         comments_Choice.On_Changed (on_Comments_changed'Access);

         gtk.Check_Button.Gtk_New (print_Check, "Pretty print");
         print_Check.Set_Tooltip_Text (Printing_Tip);
         print_Check.Set_Active       (saved_Options.pretty_Printing);     -- Ahead of the handler, which remembers it.
         print_Check.Set_Sensitive    (Pretty.ada_Printer /= "" or else Pretty.c_Printer (is_CPP => False) /= "");
         print_Check.On_Toggled       (on_Printing_toggled'Access);

         Gtk_New (libraries_Entry);
         libraries_Entry.Set_Placeholder_Text ("-lxml2");
         libraries_Entry.Set_Tooltip_Text     (  "The libraries which Compile links the wrapper with, to check that they have all that it binds:"
                                               & " as the linker is given them (-lxml2 -L/opt/lib), or by name alone (xml2)."
                                               & " A relative path is taken from the folder of the interface file."
                                               & " The wrapper is not linked while there are none.");

         entry_Bar.Pack_Start (options_Label,   Expand => False, Padding => 4);
         entry_Bar.Pack_Start (options_Entry,   Expand => True);
         entry_Bar.Pack_Start (thicken_Check,   Expand => False, Padding => 4);
         entry_Bar.Pack_Start (comments_Choice, Expand => False, Padding => 4);
         entry_Bar.Pack_Start (print_Check,     Expand => False, Padding => 4);
         entry_Bar.Pack_Start (libraries_Label, Expand => False, Padding => 4);
         entry_Bar.Pack_Start (libraries_Entry, Expand => True);
      end;


      -- The editor, over the messages.
      --
      Gtk_New (text_View);
      text_View.On_Draw               (on_numbers_Draw'Access, After => True);
      text_View.On_Button_Press_Event (on_text_Press'Access);
      text_View.On_Focus_In_Event     (on_view_Focus'Access);
      text_View.On_Focus_Out_Event    (on_text_Focus_out'Access);
      text_View.On_Populate_Popup     (on_text_Menu 'Access);
      text_View.On_Query_Tooltip      (on_text_Tooltip'Access);
      text_View.On_Style_Updated      (on_view_Style_updated'Access);
      text_View.Set_Has_Tooltip       (True);
      the_Text := text_View.Get_Buffer;
      fit_Numbers (text_View);

      for Each of syntax_Tags
      loop
         Each := the_Text.Create_Tag;
      end loop;

      pango.Enums.Set_Property (syntax_Tags (Syntax.Comment),
                                gtk.Text_Tag.Style_Property,
                                pango.Enums.Pango_Style_Italic);

      unseen_Tag := the_Text.Create_Tag;     -- After those of the syntax, so that its colour is drawn over theirs.

      same_Tag := the_Text.Create_Tag;     -- After those of the syntax, so as to be drawn over them, and before those of the matches, to be drawn under.
      gdk.RGBA.Set_Property (same_Tag,
                             gtk.Text_Tag.Background_Rgba_Property,
                             (Red => 0.3, Green => 0.55, Blue => 1.0, Alpha => 0.25));     -- A faint blue, which shows on a light theme and on a dark.

      bracket_Tag := the_Text.Create_Tag;
      gdk.RGBA.Set_Property (bracket_Tag,
                             gtk.Text_Tag.Background_Rgba_Property,
                             (Red => 0.25, Green => 0.75, Blue => 0.35, Alpha => 0.35));     -- A faint green.
      pango.Enums.Set_Property (bracket_Tag,
                                gtk.Text_Tag.Weight_Property,
                                pango.Enums.Pango_Weight_Bold);

      unpaired_Tag := the_Text.Create_Tag;
      gdk.RGBA.Set_Property (unpaired_Tag,
                             gtk.Text_Tag.Background_Rgba_Property,
                             (Red => 1.0, Green => 0.25, Blue => 0.2, Alpha => 0.45));     -- A red.
      pango.Enums.Set_Property (unpaired_Tag,
                                gtk.Text_Tag.Weight_Property,
                                pango.Enums.Pango_Weight_Bold);

      text_Found := the_Text.Create_Tag;     -- After those of the syntax, so as to be drawn over them.
      gdk.RGBA.Set_Property (text_Found,
                             gtk.Text_Tag.Background_Rgba_Property,
                             found_Colour);

      text_Current := the_Text.Create_Tag;
      gdk.RGBA.Set_Property (text_Current,
                             gtk.Text_Tag.Background_Rgba_Property,
                             current_Colour);

      warned_Tag := the_Text.Create_Tag;     -- For the source, which shares the tags of the text, under the line which is gone to.
      gdk.RGBA.Set_Property (warned_Tag,
                             gtk.Text_Tag.Paragraph_Background_Rgba_Property,
                             (Red => 1.0, Green => 0.0, Blue => 0.0, Alpha => 0.12));     -- A faint red, which shows on a light theme and on a dark.

      line_Tag := the_Text.Create_Tag;
      gdk.RGBA.Set_Property (line_Tag,
                             gtk.Text_Tag.Paragraph_Background_Rgba_Property,
                             (Red => 1.0, Green => 0.8, Blue => 0.0, Alpha => 0.3));      -- The amber of the matches.

      ignored_Tag := the_Text.Create_Tag;
      glib.Properties.Set_Property (ignored_Tag, gtk.Text_Tag.Strikethrough_Property, True);

      acted_Tag := the_Text.Create_Tag;
      pango.Enums.Set_Property (acted_Tag,
                                gtk.Text_Tag.Underline_Property,
                                pango.Enums.Pango_Underline_Single);

      text_View.On_Style_Updated (on_Style_updated'Access);

      Gtk_New (messages_View);
      messages_View.Set_Editable       (False);
      messages_View.Set_Cursor_Visible (False);
      messages_View.Set_Wrap_Mode      (Wrap_Word_Char);
      messages_View.On_Button_Release_Event (on_message_Click'Access);
      messages_View.On_Button_Press_Event   (on_message_Press'Access);
      messages_View.On_Populate_Popup       (on_message_Menu'Access);
      messages_View.On_Focus_In_Event       (on_view_Focus  'Access);
      the_Messages := messages_View.Get_Buffer;
      the_Messages.On_Changed  (on_Messages_changed'Access);
      the_Messages.On_Mark_Set (on_Mark_set        'Access);

      place_Tag := the_Messages.Create_Tag;
      pango.Enums.Set_Property (place_Tag,
                                gtk.Text_Tag.Underline_Property,
                                pango.Enums.Pango_Underline_Single);

      progress_Tag := the_Messages.Create_Tag;

      listed_Tag := the_Messages.Create_Tag;
      fresh_Tag := the_Messages.Create_Tag;
      pango.Enums.Set_Property (fresh_Tag,
                                gtk.Text_Tag.Weight_Property,
                                pango.Enums.Pango_Weight_Bold);

      message_Found := the_Messages.Create_Tag;
      gdk.RGBA.Set_Property (message_Found,   gtk.Text_Tag.Background_Rgba_Property, found_Colour);

      message_Current := the_Messages.Create_Tag;
      gdk.RGBA.Set_Property (message_Current, gtk.Text_Tag.Background_Rgba_Property, current_Colour);

      declare
         the_End : gtk.Text_Iter.Gtk_Text_Iter;
      begin
         the_Messages.Get_End_Iter (the_End);
         messages_End := the_Messages.Create_Mark (Where        => the_End,
                                                   Left_Gravity => False);     -- So it stays at the end as text is added.
      end;

      -- The source, beside the editor, which is shown only once a file is to be shown.
      --
      declare
         source_Bar   : Gtk_Box;
         close_Button : Gtk_Button;
      begin
         Gtk_New (source_Panes, Orientation_Horizontal);
         Gtk_New (source_Box,   Orientation_Vertical,   Spacing => 0);
         Gtk_New (source_Bar,   Orientation_Horizontal, Spacing => 4);
         source_Bar.Set_Border_Width (2);

         Gtk_New (source_Label);
         source_Label.Set_Xalign    (0.0);
         source_Label.Set_Ellipsize (pango.Layout.Ellipsize_Start);     -- The end of its name tells the most.
         source_Bar.Pack_Start (source_Label, Expand => True, Padding => 4);

         Gtk_New (close_Button, "Close");
         close_Button.Set_Tooltip_Text ("Close the file (Escape, where it has the focus)");
         close_Button.On_Clicked       (on_close_Source'Access);
         source_Bar.Pack_End (close_Button, Expand => False);

         gtk.Text_Buffer.Gtk_New (the_Source, Table => the_Text.Get_Tag_Table);     -- So that its syntax is coloured as the text's is.

         declare
            Start : gtk.Text_Iter.Gtk_Text_Iter;
         begin
            the_Source.Get_Start_Iter (Start);
            line_Start := the_Source.Create_Mark (Where => Start);
         end;

         Gtk_New (source_View, the_Source);
         source_View.Set_Editable (False);
         source_View.On_Draw               (on_numbers_Draw'Access, After => True);
         source_View.On_Style_Updated      (on_view_Style_updated'Access);
         fit_Numbers (source_View);
         source_View.On_Focus_In_Event     (on_view_Focus  'Access);
         the_Source .On_Mark_Set           (on_Mark_set    'Access);
         source_View.On_Button_Press_Event (on_source_Press'Access);
         source_View.On_Populate_Popup     (on_source_Menu 'Access);
         source_View.On_Query_Tooltip      (on_source_Tooltip'Access);
         source_View.Set_Has_Tooltip       (True);

         source_Box.Pack_Start (source_Bar,             Expand => False);
         source_Box.Pack_Start (scrolled (source_View), Expand => True);

         source_Panes.Pack1 (scrolled (text_View), Resize => True, Shrink => False);
         source_Panes.Pack2 (source_Box,           Resize => True, Shrink => False);

         text_View  .Get_Vadjustment.On_Value_Changed (on_view_Scrolled'Access);     -- Once each is in its scroller, which gives it these.
         text_View  .Get_Vadjustment.On_Changed       (on_view_Scrolled'Access);     -- As the window is made larger.
         source_View.Get_Vadjustment.On_Value_Changed (on_view_Scrolled'Access);
         source_View.Get_Vadjustment.On_Changed       (on_view_Scrolled'Access);

         source_Box.Show_All;                   -- Its parts,
         source_Box.Set_No_Show_All (True);     -- but not the source when the window is shown.
         source_Box.Hide;
      end;

      -- The find bar, over the editor and the source, which is shown only while the text is
      -- searched. It is not over the editor alone, as it is too wide for the half of the window.
      --
      declare
         previous_Button : Gtk_Button;
         next_Button     : Gtk_Button;
         close_Button    : Gtk_Button;
      begin
         Gtk_New (find_Bar,   Orientation_Horizontal, Spacing => 4);
         Gtk_New (editor_Box, Orientation_Vertical,   Spacing => 0);
         find_Bar.Set_Border_Width (2);

         gtk.Search_Entry.Gtk_New (find_Entry);
         find_Entry.Set_Placeholder_Text ("Find");
         find_Entry.Set_Tooltip_Text     ("Return, or F3, goes to the next match, and Shift+F3 to the one before. Escape closes the bar.");
         find_Entry.Set_Width_Chars      (20);
         find_Entry.On_Search_Changed    (on_find_Changed  'Access);
         find_Entry.On_Activate          (on_find_Activate 'Access);
         find_Entry.On_Next_Match        (on_next_Match    'Access);
         find_Entry.On_Previous_Match    (on_previous_Match'Access);
         find_Bar.Pack_Start (find_Entry, Expand => False);

         add_Button (previous_Button, "Previous", on_find_Previous'Access, "Go to the match before (Shift+F3)", Into => find_Bar);
         add_Button (next_Button,     "Next",     on_find_Next    'Access, "Go to the next match (F3)",         Into => find_Bar);

         gtk.Check_Button.Gtk_New (case_Check, "Match case");
         case_Check.Set_Tooltip_Text ("Find only what has the same capitals");
         case_Check.On_Toggled       (on_Option_toggled'Access);
         find_Bar.Pack_Start (case_Check, Expand => False, Padding => 4);

         gtk.Check_Button.Gtk_New (words_Check, "Whole words");
         words_Check.Set_Tooltip_Text ("Find only what is not a part of a longer name: 'free' but not 'xmlFree' nor 'freeList'");
         words_Check.On_Toggled       (on_Option_toggled'Access);
         find_Bar.Pack_Start (words_Check, Expand => False, Padding => 4);

         Gtk_New (found_Label);
         found_Label.Set_Width_Chars (20);
         found_Label.Set_Xalign      (0.0);
         found_Label.Set_Ellipsize   (pango.Layout.Ellipsize_End);     -- Rather than widen the window.
         find_Bar.Pack_Start (found_Label, Expand => False, Padding => 4);

         Gtk_New (replace_Entry);
         replace_Entry.Set_Placeholder_Text ("Replace with");
         replace_Entry.Set_Width_Chars      (20);
         find_Bar.Pack_Start (replace_Entry, Expand => False);

         add_Button (replace_Button, "Replace",     on_Replace    'Access, "Replace the match which is selected, and go to the next", Into => find_Bar);
         add_Button (all_Button,     "Replace all", on_replace_All'Access, "Replace every match, as one edit to undo",                 Into => find_Bar);

         Gtk_New (close_Button, "Close");
         close_Button.Set_Tooltip_Text ("Close the find bar (Escape)");
         close_Button.On_Clicked       (on_close_Find'Access);
         find_Bar.Pack_End (close_Button, Expand => False);

         editor_Box.Pack_Start (find_Bar,     Expand => False);
         editor_Box.Pack_Start (source_Panes, Expand => True);

         find_Bar.Show_All;                     -- Its parts,
         find_Bar.Set_No_Show_All (True);       -- but not the bar when the window is shown.
         find_Bar.Hide;
      end;


      -- What is shown of the messages, over them.
      --
      declare
         messages_Box    : Gtk_Box;
         messages_Bar    : Gtk_Box;
         warnings_Check  : gtk.Check_Button.Gtk_Check_Button;
         previous_Button : Gtk_Button;
         next_Button     : Gtk_Button;
      begin
         Gtk_New (messages_Box, Orientation_Vertical,   Spacing => 0);
         Gtk_New (messages_Bar, Orientation_Horizontal, Spacing => 4);
         messages_Bar.Set_Border_Width (2);

         gtk.Check_Button.Gtk_New (warnings_Check, "Warnings only");
         warnings_Check.Set_Tooltip_Text ("Hide the lines which only tell how far swig4ada has got");
         warnings_Check.On_Toggled (on_Warnings_toggled'Access);
         messages_Bar.Pack_Start (warnings_Check, Expand => False, Padding => 4);

         add_Button (previous_Button, "Previous warning", on_previous_Warning'Access, "Go to the warning before (Shift+F8)", Into => messages_Bar);
         add_Button (next_Button,     "Next warning",     on_next_Warning    'Access, "Go to the next warning (F8)",         Into => messages_Bar);

         add_Key (previous_Button, GDK_F8, Shift_Mask);
         add_Key (next_Button,     GDK_F8, 0);

         messages_Box.Pack_Start (messages_Bar,            Expand => False);
         messages_Box.Pack_Start (scrolled (messages_View), Expand => True);

         messages_View.Get_Vadjustment.On_Value_Changed (on_view_Scrolled'Access);     -- Once it is in its scroller.
         messages_View.Get_Vadjustment.On_Changed       (on_view_Scrolled'Access);

         messages_Panes.Pack1 (editor_Box,   Resize => True,  Shrink => False);
         messages_Panes.Pack2 (messages_Box, Resize => True,  Shrink => False);
         messages_Panes.Set_Position (500);     -- Until it is mapped, where it was left.
         messages_Panes.On_Map       (on_messages_Map'Access);
      end;


      -- The footer.
      --
      Gtk_New (status_Label);
      Gtk_New (cursor_Label);

      status_Label.Set_Ellipsize (pango.Layout.Ellipsize_End);     -- Else a long status widens the window.

      Footer.Pack_Start (status_Label, Expand => False);
      Footer.Pack_End   (cursor_Label, Expand => False);


      Column.Pack_Start (tool_Bar,       Expand => False);
      Column.Pack_Start (entry_Bar,      Expand => False);
      Column.Pack_Start (messages_Panes, Expand => True);
      Column.Pack_Start (Footer,         Expand => False);

      the_Window.Add (Column);

      the_Text.On_Modified_Changed (on_Modified_changed'Access);
      the_Text.On_Changed          (on_Text_changed    'Access);
      the_Text.On_Mark_Set         (on_Mark_set        'Access);

      the_Text.On_Begin_User_Action (on_begin_Action'Access);
      the_Text.On_End_User_Action   (on_end_Action  'Access);
      the_Text.On_Insert_Text       (on_Insert      'Access);
      the_Text.On_Delete_Range      (on_Delete_range'Access);

      Document_is (Filename => "", Text => "");
      text_View.Grab_Focus;
      the_Window.Show_All;

      disk_Ticker := glib.Main.Timeout_Add (Interval => 1000,     -- Milliseconds.
                                            Func     => on_disk_Tick'Access);
      set_Colours;     -- Now that the theme's are known.

      gtk.Css_Provider.Gtk_New (zoom_Style);
      gtk.Style_Context.Add_Provider_For_Screen (the_Window.Get_Screen, gtk.Css_Provider."+" (zoom_Style),
                                                 Priority => gtk.Style_Provider.Priority_Application);
      begin
         zoom_to (saved_Options.Zoom, Saving => False);
      exception
         when E : others =>
            show_Status ("Unable to read the zoom: " & ada.Exceptions.exception_Message (E));
      end;

      if Filename /= ""
      then
         load (Filename);
      end if;
   end open;


end swig4ada_GUI.main_Window;
