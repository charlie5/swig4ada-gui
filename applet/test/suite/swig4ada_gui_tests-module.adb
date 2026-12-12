with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Module,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.IO_Exceptions,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Module
is
   use
        Ahven,
        swig4ada_GUI.Module,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   function full (Name : in String) return String
   is (scratch_Folder & '/' & Name);


   procedure make (Name : in String;   Text : in String := "")
   --
   -- Makes a file in the scratch folder.
   --
   is
      use ada.Directories;
   begin
      create_Path (containing_Directory (full (Name)));
      swig4ada_GUI.text_File.save (full (Name), Text);
   end make;



   procedure check (Actual : in swig4ada_GUI.Filenames.Vector;   Expected : in String)
   --
   -- Each of those expected has a '|' after it, and '~' stands for the scratch folder.
   --
   is
      Image : unbounded_String;
   begin
      for Each of Actual
      loop
         if swig4ada_GUI.Filenames.is_Within (Each, scratch_Folder)
         then   append (Image, '~' & Each (Each'First + scratch_Folder'Length .. Each'Last) & '|');
         else   append (Image, Each & '|');
         end if;
      end loop;

      assert (Image = Expected,   "'" & to_String (Image) & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure Headers_Test
   is
      the_Module : Item;
   begin
      make ("a/one.h");
      make ("a/two.h");
      make ("a/three.h");
      make ("a/four.h");
      make ("a/not.h");
      make ("b/five.h");
      make ("a/part.i",   "%include ""four.h""" & LF);
      make ("a/foo.i",    "%module (directors=""1"") foo_c // Comment." & LF
                        & "%{"                                         & LF
                        & "#include ""not.h"""                         & LF
                        & "%}"                                         & LF
                        & "// %include ""not.h"""                      & LF
                        & "/* %include ""not.h"" */"                   & LF
                        & "%include <std_string.i>"                    & LF
                        & "  %include ""one.h"" // Comment."           & CR & LF
                        & "%include two.h"                             & LF
                        & "%import  ""three.h"""                       & LF
                        & "%include ""part.i"""                        & LF
                        & "%include <five.h>");

      the_Module := to_Module (full ("a/foo.i"), Options => "-I../b");

      assert (the_Module.Name     = "foo_c",            "the name is '" & to_String (the_Module.Name) & "' ... failed !");
      assert (the_Module.Filename = full ("a/foo.i"),   "the file is '" & to_String (the_Module.Filename) & "' ... failed !");
      check  (the_Module.Bound,    "~/a/one.h|~/a/two.h|~/a/four.h|~/b/five.h|");
      check  (the_Module.Known,    "~/a/three.h|");
      check  (the_Module.Folders,  "~/b|");
   end Headers_Test;



   procedure edited_Text_Test
   --
   -- The text of the interface file, as edited, is read rather than the file, which need not
   -- be there. What it includes is found from its folder, and those which it imports follow
   -- those which it binds.
   --
   is
   begin
      make ("e/saved.h");
      make ("e/edited.h");
      make ("e/known.h");
      make ("e/part.i",  "%include ""saved.h""");
      make ("e/foo.i",   "%include ""saved.h""");

      check (Headers_of (full ("e/foo.i"), Options => "",
                                           Text    =>   "%import ""known.h"""  & LF
                                                      & "%include ""edited.h""" & LF
                                                      & "%include ""part.i"""),
             "~/e/edited.h|~/e/saved.h|~/e/known.h|");

      check (Headers_of (full ("e/unsaved.i"), Options => "",
                                               Text    => "%include ""edited.h"""),
             "~/e/edited.h|");
   end edited_Text_Test;



   procedure imported_Modules_Test
   --
   -- The headers of a module which the module itself imports are bound by that.
   --
   is
      the_Module : Item;
   begin
      make ("base.h");
      make ("top.h");
      make ("base.i",   "%module base" & LF & "%import ""top.i"" // In a circle." & LF & "%include ""base.h""");
      make ("top.i",    "%import ""base.i""" & LF & "%module top" & LF & "%include ""top.h""");

      the_Module := to_Module (full ("top.i"), Options => "");

      assert (the_Module.Name = "top",   "the name is '" & to_String (the_Module.Name) & "' ... failed !");
      check  (the_Module.Bound,      "~/base.h|~/top.h|");
      check  (the_Module.Imported,   "~/base.h|");
   end imported_Modules_Test;



   procedure Options_Test
   is
      the_Module : Item;
   begin
      make ("a/foo.i", "%module foo");

      the_Module := to_Module (full ("a/foo.i"),
                               Options => "-c++ -outdir ../out -o ""x y.cxx"" -DA -DB=""c d"" -I. -I/usr/include -I""../my inc"" -w302 -namespace lace -cpperraswarn");

      check  (the_Module.Options,   "-DA|-DB=c d|-namespace|lace|-cpperraswarn|");
      check  (the_Module.Folders,   "~/a|/usr/include|~/my inc|");
      assert (the_Module.is_CPP,    "'-c++' is given ... failed !");
   end Options_Test;



   procedure CPP_Test
   --
   -- The options of a module may not be known, as it may never have been generated by the GUI.
   --
   is
   begin
      make ("c.h",     "int f (void);");
      make ("cpp.h",   "class Foo;");
      make ("c.i",     "%include ""c.h""");
      make ("cpp.i",   "%include ""cpp.h""");

      assert (not to_Module (full ("c.i"),   Options => "").is_CPP,   "'c.i' is of C ... failed !");
      assert (    to_Module (full ("cpp.i"), Options => "").is_CPP,   "'cpp.i' is of C++ ... failed !");
   end CPP_Test;



   procedure missing_Module_Test
   is
      the_Module : Item;
   begin
      the_Module := to_Module (full ("missing.i"), Options => "");
      fail ("a missing interface file gave '" & to_String (the_Module.Filename) & "' ... failed !");

   exception
      when ada.IO_Exceptions.Name_Error =>
         null;
   end missing_Module_Test;



   overriding
   procedure set_Up (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      make_scratch_Folder;
   end set_Up;



   overriding
   procedure tear_Down (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      rid_scratch_Folder;
   end tear_Down;



   procedure included_File_Test
   --
   -- Each file is looked for as swig4ada looks for it.
   --
   is
      function found (Name    : in String;
                      Options : in String := "-I../inc";
                      Library : in String := full ("lib")) return String
      --
      -- The scratch folder is given as '~'.
      --
      is
         Result : constant String := included_File (Name, Folder  => full ("i"),
                                                          Options => Options,
                                                          Library => Library);
      begin
         if swig4ada_GUI.Filenames.is_Within (Result, scratch_Folder)
         then   return '~' & Result (Result'First + scratch_Folder'Length .. Result'Last);
         else   return Result;
         end if;
      end found;


      procedure check (Actual : in String;   Expected : in String)
      is
      begin
         assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
      end check;

   begin
      make ("i/beside.h");
      make ("i/both.h");
      make ("inc/both.h");
      make ("inc/inc.h");
      make ("inc/sub/deep.h");
      make ("inc/first.i");
      make ("lib/first.i");
      make ("lib/ada/ada.i");
      make ("lib/ada/twice.i");
      make ("lib/twice.i");
      make ("lib/plain.swg");

      check (found ("beside.h"),         "~/i/beside.h");
      check (found ("both.h"),           "~/i/both.h");          -- Beside the interface file, rather than in a '-I' folder.
      check (found ("inc.h"),            "~/inc/inc.h");         -- The folder is taken from that of the interface file.
      check (found ("sub/deep.h"),       "~/inc/sub/deep.h");
      check (found ("first.i"),          "~/inc/first.i");       -- In a '-I' folder, rather than in the library.
      check (found ("ada.i"),            "~/lib/ada/ada.i");
      check (found ("twice.i"),          "~/lib/ada/twice.i");   -- The folder for Ada first.
      check (found ("plain.swg"),        "~/lib/plain.swg");
      check (found (full ("inc/inc.h"),
                    Options => ""),      "~/inc/inc.h");         -- An absolute name.

      check (found ("nosuch.h"),         "");
      check (found ("inc.h",
                    Options => ""),      "");

      declare
         use ada.Directories;

         prior_Folder : constant String := current_Directory;
      begin
         set_Directory (full ("lib"));     -- Where 'twice.i' would be found, were it looked for there.
         check (found ("twice.i",
                       Library => ""),   "");                    -- As when swig4ada can not be run.
         set_Directory (prior_Folder);

      exception
         when others =>
            set_Directory (prior_Folder);
            raise;
      end;

      check (found ("",
                    Options => "-I."),   "");
      check (found ("sub"),              "");                    -- A folder.

      if ada.Directories.exists ("/usr/include/stdio.h")
      then
         check (found ("stdio.h"),       "/usr/include/stdio.h");
      end if;
   end included_File_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Module Tests");

      Framework.add_test_Routine (T, Headers_Test         'Access, "Headers Test");
      Framework.add_test_Routine (T, edited_Text_Test     'Access, "edited Text Test");
      Framework.add_test_Routine (T, imported_Modules_Test'Access, "imported Modules Test");
      Framework.add_test_Routine (T, Options_Test         'Access, "Options Test");
      Framework.add_test_Routine (T, CPP_Test             'Access, "C++ Test");
      Framework.add_test_Routine (T, missing_Module_Test  'Access, "missing Module Test");
      Framework.add_test_Routine (T, included_File_Test   'Access, "included File Test");
   end initialize;


end swig4ada_GUI_Tests.Module;
