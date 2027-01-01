with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,
     swig4ada_GUI.Module,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.IO_Exceptions,
     ada.Strings.fixed,
     ada.Strings.maps,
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
      check  (the_Module.Own,      "~/a/one.h|~/a/two.h|~/a/four.h|~/b/five.h|");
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



   procedure own_Headers_Test
   --
   -- Those which the module binds itself are those which it first comes to by an '%include',
   -- as SWIG reads a file once, and not in a module which it imports.
   --
   is
   begin
      make ("o/first_imported.h");
      make ("o/first_included.h");
      make ("o/twice.h");
      make ("o/nested.h");
      make ("o/of_module.h");
      make ("o/part.i",     "%include ""nested.h""");
      make ("o/module.i",   "%module other" & LF & "%include ""of_module.h""");

      check (own_Headers (full ("o/foo.i"), Options => "",
                                            Text    =>   "%import  ""first_imported.h""" & LF
                                                       & "%include ""first_imported.h""" & LF
                                                       & "%include ""first_included.h""" & LF
                                                       & "%import  ""first_included.h""" & LF
                                                       & "%include ""twice.h"""          & LF
                                                       & "%include ""twice.h"""          & LF
                                                       & "%import  ""module.i"""         & LF
                                                       & "%include ""of_module.h"""      & LF     -- Which the module has come to.
                                                       & "%include ""part.i"""),
             "~/o/first_included.h|~/o/twice.h|~/o/nested.h|");
   end own_Headers_Test;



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
      check  (the_Module.Own,        "~/top.h|");
   end imported_Modules_Test;



   procedure Options_Test
   is
      the_Module : Item;
   begin
      make ("a/foo.i", "%module foo");

      the_Module := to_Module (full ("a/foo.i"),
                               Options => "-c++ -outdir ../out -o ""x y.cxx"" -DA -DB=""c d"" -UC -I. -I/usr/include -I""../my inc"" -w302 -namespace lace -cpperraswarn -std=c++17 -platform-macros -cpp-exceptions -no-check-layout");

      check  (the_Module.Options,   "-DA|-DB=c d|-UC|-namespace|lace|-cpperraswarn|-std=c++17|-platform-macros|-cpp-exceptions|");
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



   procedure include_Name_Test
   --
   -- Each header is named so that swig4ada finds it from the folder of the interface file.
   --
   is
      function name (Header : in String;   Options : in String := "") return String
      is
         Result : constant String := include_Name (full (Header), Folder  => full ("p/b/i"),
                                                                  Options => Options);
      begin
         if swig4ada_GUI.Filenames.is_Within (Result, scratch_Folder)
         then   return '~' & Result (Result'First + scratch_Folder'Length .. Result'Last);
         else   return Result;
         end if;
      end name;


      procedure check (Actual : in String;   Expected : in String)
      is
      begin
         assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
      end check;

   begin
      make ("p/b/i/beside.h");
      make ("p/b/i/sub/deep.h");
      make ("p/b/one.h");
      make ("p/inc/a.h");
      make ("p/inc/both.h");
      make ("p/inc2/both.h");
      make ("far.h");

      check (name ("p/b/i/beside.h"),                     "beside.h");                -- Beside the interface file,
      check (name ("p/b/i/sub/deep.h"),                   "sub/deep.h");              -- or below it.
      check (name ("p/inc/a.h",  "-I../../inc"),          "a.h");                     -- From a '-I' folder.
      check (name ("p/inc/both.h",  "-I../../inc -I../../inc2"),  "both.h");
      check (name ("p/inc2/both.h", "-I../../inc -I../../inc2"),  "../../inc2/both.h");   -- Not where another of the name is found ahead of it.
      check (name ("p/b/one.h"),                          "../one.h");                -- From a folder above, by '../',
      check (name ("p/inc/a.h"),                          "../../inc/a.h");           -- at most two up,
      check (name ("far.h"),                              "~/far.h");                 -- else by its own name.

      check (include_Name ("/usr/include/stdio.h", Folder => full ("p/b/i"), Options => ""),
             "/usr/include/stdio.h");                                                 -- One of the system, which is not looked for,
      check (include_Name ("/usr/include/stdio.h", Folder => full ("p/b/i"), Options => "-I/usr/include"),
             "stdio.h");                                                              -- unless an option names its folder.
      check (include_Name ("/a.h",   Folder => "/",   Options => ""),   "/a.h");      -- The root, which has nothing above it,
      check (include_Name ("/a.h",   Folder => "/x",  Options => ""),   "/a.h");      -- nor is shared by '../'.
   end include_Name_Test;



   procedure Name_in_Test
   is
      procedure check (Line : in String;   Directive : in String;   Expected : in String)
      is
         Found : constant String := Name_in (Line, Directive);
      begin
         assert (Found = Expected,   "'" & Line & "' names '" & Found & "', not '" & Expected & "' ... failed !");
      end check;

   begin
      check ("%include ""a.h""",                    "%include",  "a.h");
      check ("%include <a.h>",                      "%include",  "a.h");
      check ("%include a.h",                        "%include",  "a.h");       -- Bare.
      check ("   %include ""a b.h""   ",            "%include",  "a b.h");     -- With blanks around it.
      check ("%include<a.h>",                       "%include",  "a.h");       -- With none after the directive.
      check ("%import(module=""geo"") ""geo.h""",   "%import",   "geo.h");     -- Past the options.
      check ("#include ""a.h""",                    "#include",  "a.h");
      check ("%includes a.h",                       "%include",  "");          -- Not of another word,
      check ("%include_x a.h",                      "%include",  "");
      check ("%include2 a.h",                       "%include",  "");
      check ("%import ""a.h""",                     "%include",  "");          -- nor of another directive,
      check ("%include",                            "%include",  "");          -- nor with no name.
      check ("// %include ""a.h""",                 "%include",  "");
   end Name_in_Test;



   procedure Switched_Test
   is
      procedure check (Line : in String;   Expected : in String)
      is
         Found : constant String := Switched (Line);
      begin
         assert (Found = Expected,   "'" & Line & "' is switched to '" & Found & "', not '" & Expected & "' ... failed !");
      end check;

   begin
      check ("%include <a.h>",                              "%import  <a.h>");                                 -- The name is kept where it was,
      check ("%import  <a.h>",                              "%include <a.h>");
      check ("%include   ""a.h""",                          "%import    ""a.h""");
      check ("%import <a.h>",                               "%include <a.h>");                                 -- as far as the blanks allow,
      check ("%include<a.h>",                               "%import <a.h>");
      check ("%import" & HT & "a.h",                        "%include a.h");
      check ("   %include <foo/a.h>  // The types.",        "   %import  <foo/a.h>  // The types.");           -- with what is around it.
      check ("%include <v1.0/a>",                           "%import  <v1.0/a>");                              -- A dot of a folder is not of an extension.

      check ("%include <std_string.i>",                     "");                                               -- Not of an interface file,
      check ("%import ""geo.i""",                           "");
      check ("%include <ada.swg>",                          "");
      check ("%include <x.swig>",                           "");
      check ("%import(module=""geo"") ""geo.h""",           "");                                               -- nor with options,
      check ("%import (module=""geo"") ""geo.h""",          "");
      check ("#include <a.h>",                              "");                                               -- nor of another directive,
      check ("// %include <a.h>",                           "");
      check ("%includes <a.h>",                             "");
      check ("%include",                                    "");                                               -- nor with no name.
      check ("",                                            "");
      check ("   ",                                         "");
   end Switched_Test;



   procedure Inclusions_Test
   is
      function Image (Text : in String) return String
      is
         Result : unbounded_String;
      begin
         for Each of Inclusions_in (Text)
         loop
            append (Result, Each.Directive & " " & Each.Name & Each.Line'Image & "|");
         end loop;

         return to_String (Result);
      end Image;


      procedure check (Text : in String;   Expected : in String)
      is
         Found : constant String := Image (Text);
      begin
         assert (Found = Expected,   "the inclusions are '" & Found & "', not '" & Expected & "' ... failed !");
      end check;

   begin
      check ("%module m" & LF & "%include ""a.h""" & LF & "%import <b.i>" & LF & "  %include c.h",
             "%include a.h 2|%import b.i 3|%include c.h 4|");                                           -- Each kind, in each form.
      check ("// %include ""a.h""" & LF & "/*" & LF & "%include ""b.h""" & LF & "*/" & LF & "%include ""c.h""",
             "%include c.h 5|");                                                                         -- Not in a comment,
      check ("%{" & LF & "%include ""a.h""" & LF & "%}" & LF & "%import ""b.h""",
             "%import b.h 4|");                                                                          -- nor in a block of code.
      check ("%includes x" & LF & "%ignore a;",  "");                                                    -- Not another word.
      check ("",                                  "");
      check (LF & LF & "%include ""a.h""",        "%include a.h 3|");                                     -- Its line, past blank lines.
   end Inclusions_Test;



   procedure with_Headers_Test
   --
   -- Where each header goes in, written with a '|' for each line end.
   --
   is
      function lines (Text : in String) return String
      is (ada.Strings.fixed.Translate (Text, ada.Strings.maps.to_Mapping ("|", [1 => LF])));


      procedure check (Text : in String;   Names : in String;   Expected : in String)
      --
      -- The Names are those of the headers, each with a '|' after it.
      --
      is
         the_Names : swig4ada_GUI.Filenames.Vector;
         First     : Positive := Names'First;
      begin
         for Each in Names'Range
         loop
            if Names (Each) = '|'
            then
               the_Names.append (Names (First .. Each - 1));
               First := Each + 1;
            end if;
         end loop;

         declare
            Found : constant String := ada.Strings.fixed.Translate (with_Headers (lines (Text), the_Names),
                                                                    ada.Strings.maps.to_Mapping ([1 => LF], "|"));
         begin
            assert (Found = Expected,   "'" & Text & "' with '" & Names & "' is '" & Found & "', not '" & Expected & "' ... failed !");
         end;
      end check;

   begin
      check ("%module m|%{|#include ""a.h""|%}||%include ""a.h""|",   "b.h|",                                      -- Each after the last of its kind.
             "%module m|%{|#include ""a.h""|#include ""b.h""|%}||%include ""a.h""|%include ""b.h""|");
      check ("%module m|%{|#include ""a.h""|%}||%include ""a.h""|",   "a.h|",                                      -- Not again.
             "%module m|%{|#include ""a.h""|%}||%include ""a.h""|");
      check ("%module m|%{|#include ""a.h""|%}||%include ""a.h""|",   "b.h|c.h|b.h|",                              -- Each once, in their order.
             "%module m|%{|#include ""a.h""|#include ""b.h""|#include ""c.h""|%}||%include ""a.h""|%include ""b.h""|%include ""c.h""|");
      check ("%module m|%include <a.h>|",                              "a.h|",                                     -- Within <>.
             "%module m|%{|#include ""a.h""|%}|%include <a.h>|");

      check ("%module m||%include ""a.h""|",                           "b.h|",                                     -- A block of its own, after the '%module',
             "%module m|%{|#include ""b.h""|%}||%include ""a.h""|%include ""b.h""|");
      check ("%include ""a.h""|",                                      "b.h|",                                     -- else at the start.
             "%{|#include ""b.h""|%}|%include ""a.h""|%include ""b.h""|");
      check ("",                                                       "b.h|",
             "%{|#include ""b.h""|%}|%include ""b.h""|");
      check ("%module m|%include ""a.h""",                             "b.h|",                                     -- With no line end at the last.
             "%module m|%{|#include ""b.h""|%}|%include ""a.h""|%include ""b.h""|");
      check ("%module m",                                              "b.h|",
             "%module m|%{|#include ""b.h""|%}|%include ""b.h""|");
      check ("%module m|%module n|",                                   "b.h|",                                     -- After the first.
             "%module m|%{|#include ""b.h""|%}|%module n|%include ""b.h""|");
      check ("%include ""a.h""|%module m",                             "a.h|",                                     -- But the block, as the '%include' is there.
             "%include ""a.h""|%module m|%{|#include ""a.h""|%}|");
      check ("%module m|",                                             "",                                         -- No headers.
             "%module m|");
      check ("",                                                       "",
             "");

      check ("%module m|%include <std_string.i>|%include ""a.h""|%include <std_vector.i>|",   "b.h|",            -- After the last header, not a library file,
             "%module m|%{|#include ""b.h""|%}|%include <std_string.i>|%include ""a.h""|%include ""b.h""|%include <std_vector.i>|");
      check ("%include ""a.h""|%include <x.swg>|",                    "b.h|",
             "%{|#include ""b.h""|%}|%include ""a.h""|%include ""b.h""|%include <x.swg>|");
      check ("%module m|%include <std_string.i>|%ignore f;|",         "b.h|",                                     -- else at the end, after the directives
             "%module m|%{|#include ""b.h""|%}|%include <std_string.i>|%ignore f;|%include ""b.h""|");          -- which may act on it,
      check ("%module m|%import ""x.h""|%ignore f;|",                 "b.h|",                                     -- as after an '%import'.
             "%module m|%{|#include ""b.h""|%}|%import ""x.h""|%ignore f;|%include ""b.h""|");
      check ("%module m|%import ""b.h""|",                             "b.h|",                                     -- Which may have it already.
             "%module m|%{|#include ""b.h""|%}|%import ""b.h""|");
      check ("%module m|/*|%include ""z.h""|*/|",                      "z.h|",                                     -- Not one in a comment.
             "%module m|%{|#include ""z.h""|%}|/*|%include ""z.h""|*/|%include ""z.h""|");

      check ("%module m|%inline %{|int f ();|%}|%{|#include ""a.h""|%}|",   "b.h|",                              -- Not in a block of '%inline',
             "%module m|%inline %{|int f ();|%}|%{|#include ""a.h""|#include ""b.h""|%}|%include ""b.h""|");
      check ("%module m|%header %{|#include ""a.h""|%}|",              "b.h|",                                     -- but in one of '%header'.
             "%module m|%header %{|#include ""a.h""|#include ""b.h""|%}|%include ""b.h""|");
      check ("%module m|%{|// headers|%}|",                            "b.h|",                                     -- At its start, where it has none,
             "%module m|%{|#include ""b.h""|// headers|%}|%include ""b.h""|");
      check ("%{ int x; %}|",                                          "b.h|",                                     -- on a line of its own,
             "%{|#include ""b.h""| int x; %}|%include ""b.h""|");
      check ("%{|#include ""a.h"" %}|",                                "b.h|",                                     -- as where the last ends the block.
             "%{|#include ""b.h""|#include ""a.h"" %}|%include ""b.h""|");
      check ("%module m|%{|#include ""a.h""|",                         "b.h|",                                     -- A block which is not closed is not used.
             "%module m|%{|#include ""b.h""|%}|%{|#include ""a.h""|%include ""b.h""|");
      check ("%module m|%{|#include ""a.h""|%}|%{|#include ""b.h""|%}|",   "c.h|",                                -- The first block.
             "%module m|%{|#include ""a.h""|#include ""c.h""|%}|%{|#include ""b.h""|%}|%include ""c.h""|");
   end with_Headers_Test;



   procedure code_Place_Test
   --
   -- Where an '#include' goes in the code, as with_Headers puts one, written with a '|' for each
   -- line end.
   --
   is
      function lines (Text : in String) return String
      is (ada.Strings.fixed.Translate (Text, ada.Strings.maps.to_Mapping ("|", [1 => LF])));


      procedure check (Text : in String;   Line : in Positive;   in_Block : in Boolean;   Hashed : in String  := "";
                                                                                      First  : in Natural := 0)
      --
      -- The Hashed are what the Text includes in its code, each with a '|' after it, and the
      -- First is the line of the first '#include' of the block, or 0 where that is the Line.
      --
      is
         Found : constant Place_in_Code := code_Place (lines (Text));
         Names : ada.Strings.unbounded.unbounded_String;
      begin
         for Each of Found.Hashed
         loop
            ada.Strings.unbounded.append (Names, Each & "|");
         end loop;

         assert (        Found.Line       = Line
                 and then Found.in_Block   = in_Block
                 and then Found.first_Line = (if First = 0 then Line else First)
                 and then ada.Strings.unbounded.to_String (Names) = Hashed,
                 "'" & Text & "' gives line" & Found.Line'Image & ", " & Found.in_Block'Image & ", '"
                 & ada.Strings.unbounded.to_String (Names) & "', first line" & Found.first_Line'Image & " ... failed !");
      end check;

   begin
      check ("%module m|%{|#include ""a.h""|%}||%include ""a.h""|",          4, True,  "a.h|",       First => 3);     -- After the last '#include' of the block,
      check ("%module m|%{|#include <a.h>|#include ""b.h""|%}|",              5, True,  "a.h|b.h|",   First => 3);
      check ("%module m|%{|#define X|#include <a.h>|%}|",                     5, True,  "a.h|",       First => 4);     -- The first '#include', after a '#define',
      check ("%module m|%{ #include <a.h>|#include <b.h>|%}|",                4, True,  "b.h|",       First => 3);     -- of a line within the block.
      check ("%module m|%{|// headers|%}|%include ""a.h""|",                  3, True);               -- else at its start,
      check ("%module m|%{ #include ""a.h"" %}|%include ""a.h""|",            3, False);              -- else in a block of its own after it,
      check ("%module m|%include ""a.h""|",                                   2, False);              -- or after the '%module',
      check ("%module m",                                                     2, False);
      check ("%include ""a.h""|",                                             1, False);              -- or at the start.
      check ("%module m|%inline %{|int f ();|%}|",                            2, False);              -- Not in a block of '%inline',
      check ("%module m|%header %{|#include ""a.h""|%}|",                     4, True,  "a.h|",       First => 3);     -- but in one of '%header'.
      check ("%{|#include ""a.h""|%}",                                        3, True,  "a.h|",       First => 2);     -- With no line end at the last.
   end code_Place_Test;



   procedure Macros_Test
   --
   -- Those which may be defined ahead of a line: by the options, by the interface file, and by
   -- the files which it includes ahead of the line, all of an interface file of those.
   --
   is
      use swig4ada_GUI.Header;


      function Image (Macros : in Known_Macros) return String
      --
      -- As 'A B ...|whole|199711'.
      --
      is
         Result : unbounded_String;
      begin
         for Each of Macros.Names
         loop
            append (Result, Each & " ");
         end loop;

         return   to_String (Result) & "|" & (if Macros.is_Whole then "whole" else "part") & "|" & ada.Strings.fixed.trim (Macros.CPP_Version'Image, ada.Strings.Left)
                & (if Macros.C_Version = 0 then "" else "|" & ada.Strings.fixed.trim (Macros.C_Version'Image, ada.Strings.Left));
      end Image;


      function Names_in (File : in String) return Name_Set
      is (defined_Names (swig4ada_GUI.text_File.load (File)));

      function  ahead  is new Macros_ahead  (Names_in);
      procedure before is new Macros_before (Names_in);

      Taken : unbounded_String;     -- By for_each_Header.

      procedure take (File : in String;   Ahead : in Known_Macros)
      is
      begin
         append (Taken, ada.Directories.simple_Name (File) & ":" & Image (Ahead) & "/");
      end take;

      procedure walk is new for_each_Header (Names_in, take);


      Text : constant String :=   "%module m"              & LF     -- 1
                                & "#define OWN"            & LF
                                & "%include ""a.h"""       & LF
                                & "%include ""c.i"""       & LF
                                & "%include ""b.h"""       & LF     -- 5
                                & "#define LATE"           & LF
                                & "%include ""gone.h"""    & LF
                                & "%include ""a.h"""       & LF;


      procedure check (Line : in Positive;   Options : in String;   Expected : in String)
      is
         Actual : constant String := Image (ahead (Text, Line, Folder  => full ("macros"),
                                                               Options => Options,
                                                               Library => full ("macros/lib")));
      begin
         assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
      end check;


      procedure check_before (File : in String;   Expected : in String)
      is
         Found  : Boolean;
         Macros : Known_Macros;
      begin
         before (Text, full ("macros/" & File), Folder  => full ("macros"),
                                               Options => "-DOPT",
                                               Library => full ("macros/lib"),
                                               Found   => Found,
                                               Result  => Macros);
         declare
            Actual : constant String := Found'Image & " " & Image (Macros);
         begin
            assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
         end;
      end check_before;

   begin
      make ("macros/a.h",    "#define A_H");
      make ("macros/b.h",    "#define B_H");
      make ("macros/c.i",    "#define C_I" & LF & "%include ""d.h""" & LF & "%include ""c.i""" & LF);     -- Which includes itself, as a guard against that.
      make ("macros/d.h",    "#define D_H");

      check (1, "",                          "|whole|199711");
      check (5, "",                          "A_H C_I D_H OWN |whole|199711");     -- Not those of the line, nor after it,
      check (8, "",                          "A_H B_H C_I D_H LATE OWN |part|199711");     -- and not whole where a file is not found.
      check (1, "-DX -DY=2 -I.. -std=c++11", "X Y |whole|201103");     -- Of the options.

      check (1, "-std=c++98", "|whole|199711");
      check (1, "-std=c++03", "|whole|199711");
      check (1, "-std=c++14", "|whole|201402");
      check (1, "-std=c++17", "|whole|201703");
      check (1, "-std=c++20", "|whole|202002");
      check (1, "-std=c++23", "|whole|202302");
      check (1, "-std=c95",   "|whole|199711|199409");
      check (1, "-std=c99",   "|whole|199711|199901");
      check (1, "-std=c11",   "|whole|199711|201112");
      check (1, "-std=c17",   "|whole|199711|201710");
      check (1, "-std=c18",   "|whole|199711|201710");
      check (1, "-std=c23",   "|whole|199711|202311");
      check (1, "-std=c89",   "|whole|199711");
      check (1, "-std=c90",   "|whole|199711");

      make ("walk/a.h",      "#define A_H");
      make ("walk/b.h",      "#define B_H");
      make ("walk/c.h",      "#define C_H");
      make ("walk/late.h");
      make ("walk/n.i",      "#define N_FIRST" & LF & "%include ""c.h""" & LF & "#define N_AFTER" & LF & "%import ""n.i""" & LF & "#define N_LAST" & LF);

      walk (  "#define OWN"            & LF
            & "%include ""a.h"""       & LF
            & "%include ""n.i"""       & LF     -- Within which, ahead of c.h, and then after it, ahead of b.h.
            & "%import  ""b.h"""       & LF
            & "%include ""gone.h"""    & LF
            & "#define LATE"           & LF
            & "%include ""a.h"""       & LF     -- Once,
            & "%include ""late.h""",
            Folder  => full ("walk"),
            Options => "-DOPT",
            Library => full ("walk/lib"));

      assert (Taken =   "a.h:OPT OWN |whole|199711/c.h:A_H N_FIRST OPT OWN |whole|199711/b.h:A_H C_H N_AFTER N_FIRST N_LAST OPT OWN |whole|199711/"
                      & "late.h:A_H B_H C_H LATE N_AFTER N_FIRST N_LAST OPT OWN |part|199711/",
              "'" & to_String (Taken) & "' were taken ... failed !");

      check_before ("a.h", "TRUE OPT OWN |whole|199711");                       -- Ahead of the first inclusion of a header,
      check_before ("d.h", "TRUE A_H C_I OPT OWN |whole|199711");               -- by an interface file which is included,
      check_before ("b.h", "TRUE A_H C_I D_H OPT OWN |whole|199711");
      check_before ("e.h", "FALSE A_H B_H C_I D_H LATE OPT OWN |part|199711");  -- else of the whole text.

      declare
         Undone : constant Known_Macros := ahead ("#undef SWIG" & LF & "#undef OTHER" & LF & "%include ""a.h""", 3, Folder  => full ("macros"),
                                                                                                                  Options => "",
                                                                                                                  Library => full ("macros/lib"));
      begin
         assert (Undone.Undefined.contains ("SWIG"),        "an '#undef' of swig4ada's own should be taken ... failed !");
         assert (not Undone.Undefined.contains ("OTHER"),   "but not of another, which a header may define ... failed !");
      end;
   end Macros_Test;



   procedure platform_Option_Test
   --
   -- With '-platform-macros' swig4ada defines its macros of the platform, as it tells them, and
   -- with '-compiler-macros' those of the compiler too ('__GNUC__', and '__GNUG__' in C++), each
   -- of the value of a '-D' which defines it, as it then does, and of the standard of the
   -- options, and none which a '-U' takes away, as swig4ada does since fb7e21e0, of a '-D' and
   -- a '-U' of a name the later. A script stands in for swig4ada, which defines two of the
   -- platform, and two of the compiler with that option, and some of them by the standard, as
   -- gcc does.
   --
   is
      Folder     : constant String := scratch_Folder & "/platform_option";
      prior_Path : constant String := ada.environment_Variables.Value ("PATH");
   begin
      ada.Directories.create_Path (Folder);
      swig4ada_GUI.text_File.save (Folder & "/swig4ada", "#!/bin/sh"                                                        & LF
                                                        & "for Each; do Probe=$Each; done"                                   & LF
                                                        & "case "" $* "" in *"" -compiler-macros ""*) Own='s/@ __GNU[CG]__$/@ 14/';; *) Own='s/^$//';; esac" & LF
                                                        & "case "" $* "" in *"" -platform-macros ""*) Std='s/^$//';;"                                   & LF
                                                        & "                 *"" -std=c++17 ""*) Std='s/@ __cpp_if_constexpr$/@ 201606L/';;"               & LF
                                                        & "                 *"" -std=c99 ""*)   Std='s/@ __GNUC_STDC_INLINE__$/@ 1/';;"                    & LF
                                                        & "                 *)                  Std='s/@ __GNUC_GNU_INLINE__$/@ 1/';; esac"                  & LF
                                                        & "sed -e 's/@ __SIZEOF_LONG__$/@ 8/' -e 's/@ __linux__$/@ 1/' -e 's/@ __cplusplus$/@ 199711L/' -e ""$Own"" -e ""$Std"" ""$Probe""" & LF);
      GNAT.OS_Lib.set_Executable (Folder & "/swig4ada");
      ada.environment_Variables.set ("PATH", Folder & ":/usr/bin:/bin");

      declare
         Plain     : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-I/x");
         Given     : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-platform-macros -I/x");
         Defined   : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-D__linux__=2 -platform-macros");
         Taken     : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-platform-macros -U__linux__");
         Given_Too : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-U__linux__ -D__linux__=5 -platform-macros");
         Taken_Too : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-D__linux__=5 -U__linux__ -platform-macros");
         Plain_U   : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-DFOO -UFOO -DBAR");
         of_C      : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-compiler-macros -D__GNUC__=16");
         of_CPP    : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-c++ -compiler-macros -std=c++17");
         of_CPP98  : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-c++ -compiler-macros");
         of_C90    : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-compiler-macros");
         of_C99    : constant swig4ada_GUI.Header.Known_Macros := option_Macros ("-compiler-macros -std=c99");
         C_Under   : constant swig4ada_GUI.Header.Known_Macros := under_Standard (of_C90, of_C90, of_C99, is_CPP => False);
         CPP_Under : constant swig4ada_GUI.Header.Known_Macros := under_Standard (of_CPP98, of_CPP98, of_CPP, is_CPP => True);

         use type swig4ada_GUI.Header.Library_Function;
      begin
         assert (Plain.Predefined.is_Empty,                                          "none should be defined without the option ... failed !");
         assert (Natural (Given.Predefined.Length) = 2,                              "both should be defined with it ... failed !");
         assert (Given.Predefined ("__SIZEOF_LONG__") = "__SIZEOF_LONG__ 8",         "each of its value ... failed !");
         assert (Given.is_Whole,                                                     "they should be whole ... failed !");
         assert (Given.Names.contains ("__SIZEOF_LONG__") and then not Plain.Names.contains ("__SIZEOF_LONG__"),
                 "each should be among those which may be defined ahead ... failed !");
         assert (Defined.Predefined ("__linux__") = "__linux__ 2",                   "one which '-D' defines should be of its value ... failed !");
         assert (Defined.Names.contains ("__linux__") and then Defined.Predefined.contains ("__SIZEOF_LONG__"),
                 "the others should be defined ... failed !");
         assert (not Taken.Predefined.contains ("__linux__")
                 and then not Taken.Names.contains ("__linux__"),                    "one which '-U' takes away should not be defined ... failed !");
         assert (Taken.Predefined.contains ("__SIZEOF_LONG__"),                      "but the others should ... failed !");
         assert (Taken.Taken_away.contains ("__linux__"),                             "and it should be among those taken away ... failed !");
         assert (Given_Too.Predefined ("__linux__") = "__linux__ 5"
                 and then Given_Too.Taken_away.is_Empty,                              "a '-D' after the '-U' should hold ... failed !");
         assert (not Taken_Too.Predefined.contains ("__linux__")
                 and then Taken_Too.Taken_away.contains ("__linux__"),                "and a '-U' after the '-D' ... failed !");
         assert (not Plain_U.Names.contains ("FOO") and then Plain_U.Names.contains ("BAR"),
                 "a '-U' after a '-D' of another name should take it away too ... failed !");
         assert (not Given.Predefined.contains ("__GNUC__"),                         "those of the compiler should not be defined with '-platform-macros' ... failed !");
         assert (of_C.Predefined ("__GNUC__") = "__GNUC__ 16",                        "with '-compiler-macros', of the value of a '-D' ... failed !");
         assert (of_C.Predefined.contains ("__SIZEOF_LONG__"),                       "and with those of the platform ... failed !");
         assert (not of_C.Predefined.contains ("__GNUG__"),                          "but not those of C++ in C ... failed !");
         assert (of_CPP.Predefined ("__GNUG__") = "__GNUG__ 14",                      "which it defines in C++ ... failed !");
         assert (not of_CPP.Predefined.contains ("__cplusplus"),                    "but not the version of the language, which the options decide ... failed !");
         assert (of_CPP.CPP_Version = 201703,                                        "as '-std=c++17' does ... failed !");

         assert (of_CPP.Predefined.contains ("__cpp_if_constexpr"),                   "one of the standard's should be defined under it ... failed !");
         assert (not of_CPP98.Predefined.contains ("__cpp_if_constexpr"),             "and not under another ... failed !");
         assert (of_C90.Predefined.contains ("__GNUC_GNU_INLINE__")
                 and then not of_C90.Predefined.contains ("__GNUC_STDC_INLINE__"),    "of swig4ada's own standard, where there is none, though gcc's is later ... failed !");
         assert (of_C99.Predefined.contains ("__GNUC_STDC_INLINE__")
                 and then not of_C99.Predefined.contains ("__GNUC_GNU_INLINE__"),     "of C99's ... failed !");

         assert (CPP_Under.CPP_Version = 201703
                 and then CPP_Under.Predefined ("__cpp_if_constexpr") = "__cpp_if_constexpr 201606L"
                 and then CPP_Under.Names.contains ("__cpp_if_constexpr"),            "under a standard, those which swig4ada defines under it ... failed !");
         assert (C_Under.C_Version = 199901
                 and then C_Under.Predefined.contains ("__GNUC_STDC_INLINE__"),       "of C too ... failed !");
         assert (not C_Under.Predefined.contains ("__GNUC_GNU_INLINE__")
                 and then not C_Under.Names.contains ("__GNUC_GNU_INLINE__"),         "less those which it does not define under it ... failed !");
         assert (C_Under.Predefined.contains ("__SIZEOF_LONG__"),                     "and with the others ... failed !");

         assert (of_CPP.Library /= null and then CPP_Under.Library /= null,           "in C++, swig4ada should define those of the C++ library ... failed !");
         assert (of_C.Library = null and then Given.Library = null,                   "but not in C, nor without '-compiler-macros' ... failed !");
         assert (option_Macros ("-c++ -compiler-macros -I/abs -Irel").Folders.contains ("/abs")
                 and then Natural (option_Macros ("-c++ -compiler-macros -I/abs -Irel").Folders.Length) = 1,
                 "the folders of -I which are absolute should be kept ... failed !");
      end;

      ada.environment_Variables.set ("PATH", prior_Path);
   end platform_Option_Test;



   procedure Standard_Test
   --
   -- The standards of the language, and the option of one in place of another.
   --
   is
      procedure check (Actual : in String;   Expected : in String)
      is
      begin
         assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
      end check;

      CPP : constant Standards := Standards_of (is_CPP => True);
      C   : constant Standards := Standards_of (is_CPP => False);
   begin
      check (Option_of (CPP (CPP'First), is_CPP => True),    "-std=c++98");     -- swig4ada's own,
      check (Option_of (C   (C'First),   is_CPP => False),   "-std=c90");
      check (Option_of (CPP (CPP'Last),  is_CPP => True),    "-std=c++23");     -- and the latest.

      assert ((for all Each in CPP'First + 1 .. CPP'Last => CPP (Each).Version > CPP (Each - 1).Version),   "The standards of C++ should be the least first.");
      assert ((for all Each in C'First   + 1 .. C'Last   => C   (Each).Version > C   (Each - 1).Version),   "The standards of C should be the least first.");

      for Each of CPP     -- As option_Macros reads them.
      loop
         assert (option_Macros ("-c++ " & Option_of (Each, is_CPP => True)).CPP_Version = Each.Version,   Option_of (Each, True) & " should give its version.");
      end loop;

      for Each of C
      loop
         assert (option_Macros (Option_of (Each, is_CPP => False)).C_Version = Each.Version,   Option_of (Each, False) & " should give its version.");
      end loop;

      check (with_Standard ("",                              "-std=c++17"),   "-std=c++17");
      check (with_Standard ("-c++ -I/usr/include",           "-std=c++17"),   "-c++ -I/usr/include -std=c++17");     -- After them,
      check (with_Standard ("-c++  -std=c++11 -I/x",         "-std=c++17"),   "-c++  -std=c++17 -I/x");              -- else in place of the first,
      check (with_Standard ("-std=c++11 -I/x -std=c++14 ",   "-std=c++17"),   "-std=c++17 -I/x ");                   -- with no other,
      check (with_Standard ("-I/x -std=c99",                 "-std=c11"),     "-I/x -std=c11");
      check (with_Standard ("-I/x/-std=c99 -D-std=c99",      "-std=c11"),     "-I/x/-std=c99 -D-std=c99 -std=c11");  -- nor a word which has it within.

      check (with_Platform (""),                                 "-platform-macros");                         -- '-platform-macros' after them,
      check (with_Platform ("-c++ -I/x  "),                      "-c++ -I/x -platform-macros");
      check (with_Platform ("-platform-macros -c++"),            "-platform-macros -c++");                    -- where they have it not,
      check (with_Platform ("-D-platform-macros ""-I/a -platform-macros"""),
                                                                 "-D-platform-macros ""-I/a -platform-macros"" -platform-macros");     -- as a word.

      assert (    has_Switch ("-c++ -thicken",              "-thicken"),   "-thicken should be a word of the options ... failed !");
      assert (    has_Switch ("-c++ ""-thicken""",          "-thicken"),   "-thicken should be a word in quotes ... failed !");
      assert (not has_Switch ("-c++ ""-I/a -thicken""",     "-thicken"),   "-thicken within another word ... failed !");
      assert (not has_Switch ("-c++ -thickened -D-thicken", "-thicken"),   "another word ... failed !");
      assert (not has_Switch ("",                           "-thicken"),   "no options ... failed !");

      check (with_Switch ("",                    "-thicken", On => True),    "-thicken");                    -- The switch after them,
      check (with_Switch ("-c++ -I/x  ",         "-thicken", On => True),    "-c++ -I/x -thicken");
      check (with_Switch ("-thicken -c++",       "-thicken", On => True),    "-thicken -c++");               -- where they have it not.
      check (with_Switch ("-c++ -thicken",       "-thicken", On => False),   "-c++");                        -- Each word of it taken out,
      check (with_Switch ("-thicken  -c++ -I/x", "-thicken", On => False),   "-c++ -I/x");                   -- with the blanks after it,
      check (with_Switch ("-c++ -thicken -I/x",  "-thicken", On => False),   "-c++ -I/x");
      check (with_Switch ("-c++  -thicken ",     "-thicken", On => False),   "-c++");                        -- or ahead of it at their end,
      check (with_Switch ("-thicken",            "-thicken", On => False),   "");
      check (with_Switch ("-thicken -thicken",   "-thicken", On => False),   "");
      check (with_Switch ("-c++ -thicken -I/x -thicken", "-thicken", On => False),   "-c++ -I/x");
      check (with_Switch ("-c++ ""-thicken"" -I'/a b'",  "-thicken", On => False),   "-c++ -I'/a b'");        -- in quotes too; the others as they were,
      check (with_Switch ("-I""/a -thicken"" -c++",      "-thicken", On => False),   "-I""/a -thicken"" -c++");     -- with what is within quotes,
      check (with_Switch ("-I/a\ -thicken -c++",         "-thicken", On => False),   "-I/a\ -thicken -c++");      -- or follows a backslash,
      check (with_Switch ("-c++ -thickened",             "-thicken", On => False),   "-c++ -thickened");      -- and another word.

      assert (Comments_of ("-c++ -I/x")                     = no_Comments,        "no comments ... failed !");
      assert (Comments_of ("-c++ -doxygen")                 = doxygen_Comments,   "Doxygen's comments ... failed !");
      assert (Comments_of ("-comments -c++")                = all_Comments,       "all comments ... failed !");
      assert (Comments_of ("-doxygen -comments")            = all_Comments,       "all comments, as -comments writes Doxygen's too ... failed !");
      assert (Comments_of ("-D-comments ""-I/a -doxygen""") = no_Comments,        "no comments, but within other words ... failed !");

      check (with_Comments ("-c++",                    doxygen_Comments),   "-c++ -doxygen");           -- The switch of the choice after them,
      check (with_Comments ("-c++ -doxygen -I/x",      all_Comments),       "-c++ -I/x -comments");     -- less the other,
      check (with_Comments ("-comments -c++",          doxygen_Comments),   "-c++ -doxygen");
      check (with_Comments ("-c++ -comments",          all_Comments),       "-c++ -comments");          -- where they have it not;
      check (with_Comments ("-c++ -doxygen -comments", no_Comments),        "-c++");                    -- else neither.

      check (with_Folder ("",                   "/opt/x"),     "-I/opt/x");                       -- '-I' of the folder after them,
      check (with_Folder ("-c++ -I/a  ",        "/opt/x"),     "-c++ -I/a -I/opt/x");
      check (with_Folder ("-I/opt/x -c++",      "/opt/x"),     "-I/opt/x -c++");                  -- where they give it not,
      check (with_Folder ("-c++ -I /opt/x",     "/opt/x"),     "-c++ -I /opt/x");                 -- as one word or two,
      check (with_Folder ("-I/opt/x/y",         "/opt/x"),     "-I/opt/x/y -I/opt/x");            -- nor another.

      check (with_Definition ("",                          "-D_GNU_SOURCE=1"),   "-D_GNU_SOURCE=1");                     -- The definition after them,
      check (with_Definition ("-I/x ",                     "-D_GNU_SOURCE=1"),   "-I/x -D_GNU_SOURCE=1");
      check (with_Definition ("-D_GNU_SOURCE -I/x",        "-D_GNU_SOURCE=1"),   "-D_GNU_SOURCE -I/x");                  -- where they define it not,
      check (with_Definition ("-D _GNU_SOURCE=2",          "-D_GNU_SOURCE=1"),   "-D _GNU_SOURCE=2");                    -- by any value,
      check (with_Definition ("-D_GNU_SOURCE_X=1",         "-D_GNU_SOURCE=1"),   "-D_GNU_SOURCE_X=1 -D_GNU_SOURCE=1");   -- nor another.
   end Standard_Test;



   procedure define_Line_Test
   --
   -- A macro with a value is defined by '%define', of which swig4ada makes no constant, and
   -- others by '#define', as one whose value is but the name of a macro with parameters.
   --
   is
      Among : swig4ada_GUI.Header.Definition_Map;
      procedure check (Actual : in String;   Expected : in String)
      is
      begin
         assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
      end check;

   begin
      check (define_Line ("__x86_64__ 1"),                              "%define __x86_64__ 1 %enddef");
      check (define_Line ("__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__"),    "%define __BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__ %enddef");
      check (define_Line ("V" & ASCII.HT & "1"),                        "%define V" & ASCII.HT & "1 %enddef");
      check (define_Line ("V ""a b"""),                                 "%define V ""a b"" %enddef");
      check (define_Line ("F (x)"),                                     "%define F (x) %enddef");                          -- A blank ahead of the parenthesis makes it the value,
      check (define_Line ("F(x) ((x) + 1)"),                            "#define F(x) ((x) + 1)");                         -- else it is of parameters.
      check (define_Line ("GUARD"),                                     "#define GUARD");                                  -- Of no value,
      check (define_Line ("GUARD " & ASCII.HT),                         "#define GUARD " & ASCII.HT);
      check (define_Line ("M 1 \"),                                     "#define M 1 \");                                  -- nor of more than a line,
      check (define_Line ("M 1" & ASCII.LF & "  + 2"),                  "#define M 1" & ASCII.LF & "  + 2");               -- as Header may give them.

      Among.insert ("_UC_DEALLOC",  "_UC_DEALLOC(f,i) ");
      Among.insert ("_UC_VALUE",    "_UC_VALUE 1");
      Among.insert ("_UC_SPACED",   "_UC_SPACED (x)");

      check (define_Line ("_GL_DEALLOC _UC_DEALLOC",    Among),         "#define _GL_DEALLOC _UC_DEALLOC");                -- swig4ada does not read
      check (define_Line ("_GL_DEALLOC  _UC_DEALLOC ",  Among),         "#define _GL_DEALLOC  _UC_DEALLOC ");              -- such a '%define' with
      check (define_Line ("_GL_DEALLOC _UC_DEALLOC"),                   "%define _GL_DEALLOC _UC_DEALLOC %enddef");        -- the arguments after it.
      check (define_Line ("_GL_VALUE _UC_VALUE",        Among),         "%define _GL_VALUE _UC_VALUE %enddef");             -- Not of a value,
      check (define_Line ("_GL_SPACED _UC_SPACED",      Among),         "%define _GL_SPACED _UC_SPACED %enddef");           -- nor of parameters.
      check (define_Line ("_GL_TWO _UC_DEALLOC (f, 1)", Among),         "%define _GL_TWO _UC_DEALLOC (f, 1) %enddef");     -- nor of a call, which may be a value,

      Among.insert ("P_CAT",   "P_CAT(a,b) P_CAT_I(a, b)");
      Among.insert ("P_CAT_I", "P_CAT_I(a,b) a ## b");

      check (define_Line ("P_REP P_CAT (P_REP_, 1)",    Among),         "#define P_REP P_CAT (P_REP_, 1)");                 -- but for one which pastes,
      check (define_Line ("P_REP P_CAT (P_REP_, 1) x",  Among),         "%define P_REP P_CAT (P_REP_, 1) x %enddef");       -- where it is the whole body,

      Among.insert ("P_FOLD",  "P_FOLD P_CAT (P_FOLD_, 1)");

      check (define_Line ("P_FOLD_2ND P_FOLD",          Among),         "#define P_FOLD_2ND P_FOLD");                       -- and so of the name of such.
   end define_Line_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Module Tests");

      Framework.add_test_Routine (T, Headers_Test         'Access, "Headers Test");
      Framework.add_test_Routine (T, edited_Text_Test     'Access, "edited Text Test");
      Framework.add_test_Routine (T, own_Headers_Test     'Access, "own Headers Test");
      Framework.add_test_Routine (T, imported_Modules_Test'Access, "imported Modules Test");
      Framework.add_test_Routine (T, Options_Test         'Access, "Options Test");
      Framework.add_test_Routine (T, CPP_Test             'Access, "C++ Test");
      Framework.add_test_Routine (T, missing_Module_Test  'Access, "missing Module Test");
      Framework.add_test_Routine (T, included_File_Test   'Access, "included File Test");
      Framework.add_test_Routine (T, include_Name_Test    'Access, "include Name Test");
      Framework.add_test_Routine (T, with_Headers_Test    'Access, "with Headers Test");
      Framework.add_test_Routine (T, code_Place_Test      'Access, "code Place Test");
      Framework.add_test_Routine (T, Inclusions_Test      'Access, "Inclusions Test");
      Framework.add_test_Routine (T, Name_in_Test         'Access, "Name_in Test");
      Framework.add_test_Routine (T, Switched_Test        'Access, "Switched Test");
      Framework.add_test_Routine (T, Macros_Test          'Access, "Macros Test");
      Framework.add_test_Routine (T, platform_Option_Test'Access, "platform Option Test");
      Framework.add_test_Routine (T, Standard_Test        'Access, "Standard Test");
      Framework.add_test_Routine (T, define_Line_Test     'Access, "define Line Test");
   end initialize;


end swig4ada_GUI_Tests.Module;
