with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Generator,
     swig4ada_GUI.Header,
     swig4ada_GUI.Module,
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Calendar,
     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Compiler
is
   use
        Ahven,
        swig4ada_GUI.Compiler,
        ada.Strings.unbounded;

   use type
        swig4ada_GUI.Filenames.Vector;

   LF : constant Character := ada.Characters.latin_1.LF;
   CR : constant Character := ada.Characters.latin_1.CR;



   procedure check (Found : in String;   Expected : in String)
   is
   begin
      assert (Found = Expected,   "'" & Found & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure save (Filename : in String;   Text : in String)
   is
   begin
      ada.Directories.create_Path    (ada.Directories.containing_Directory (Filename));
      swig4ada_GUI.text_File.save (Filename, Text);
   end save;



   procedure Names_Test
   is
   begin
      assert (    is_CPP ("-c++"),                 "'-c++' should be of C++ ... failed !");
      assert (    is_CPP ("-I""a b"" -c++ -Dx"),   "'-c++' among others should be of C++ ... failed !");
      assert (not is_CPP (""),                     "no options should not be of C++ ... failed !");
      assert (not is_CPP ("-DWITH-c++ -c+"),       "'-DWITH-c++' should not be of C++ ... failed !");     -- A word of its own.

      check (wrapper_Name ("/a/foo.i", ""),                                "/a/foo_wrap.c");
      check (wrapper_Name ("/a/foo.i", "-c++"),                            "/a/foo_wrap.cxx");
      check (wrapper_Name ("/a/foo.i", "-c++ -outdir out"),                "/a/foo_wrap.cxx");     -- Not with the specs.
      check (wrapper_Name ("/a/foo.i", "-o gen/foo.cpp -outdir /b"),       "/a/gen/foo.cpp");
      check (wrapper_Name ("/a/b c/foo.i", "-o ""../x y/w.c"""),           "/a/x y/w.c");

      check (specs_Folder ("/a/foo.i", ""),                                "/a");
      check (specs_Folder ("/a/foo.i", "-c++ -outdir out"),                "/a/out");
      check (specs_Folder ("/a/foo.i", "-o gen/foo.cpp -outdir /b"),       "/b");

      check (created_Spec ("Creating package 'geo_c.Circle'"),             "geo_c-circle.ads");     -- As swig4ada names it.
      check (created_Spec ("Creating package 'geo_c'"),                    "geo_c.ads");
      check (created_Spec ("Creating package 'a.b_C.d'"),                  "a-b_c-d.ads");
      check (created_Spec ("Creating package ''"),                         "");
      check (created_Spec ("Creating package body 'geo_c.Circle'"),        "geo_c-circle.adb");     -- Of '-thicken'.
      check (created_Spec ("Creating package body 'geo_c'"),               "geo_c.adb");
      check (created_Spec ("Creating package body ''"),                    "");
      check (created_Spec ("Creating package body"),                       "");
      check (created_Spec ("Creating package 'geo_c"),                     "");     -- Cut short.
      check (created_Spec ("  Creating package 'geo_c.Circle'"),           "");
      check (created_Spec ("Binding function: 'Creating package'"),        "");
      check (created_Spec (""),                                            "");
   end Names_Test;



   procedure Plan_Test
   is
      use
           GNAT.OS_Lib,
           ada.Calendar;

      Folder   : constant String := scratch_Folder & "/my lib";
      Support  : constant String := scratch_Folder & "/support";
      Messages : constant String :=   "Parsing C headers."                  & LF
                                    & "Creating package 'shop_c'"           & LF
                                    & "Creating package 'shop_c.Binding'"   & LF
                                    & "Creating package 'shop_c.Pointers'"  & LF     -- Which has no file, as it is empty.
                                    & "Creating package 'shop_c.Till'"      & LF
                                    & "Creating package body 'shop_c.Till'" & LF     -- Of '-thicken'.
                                    & "Ada binding generated."              & LF;
      Since    : constant Time   := Clock;
      Specs    : constant swig4ada_GUI.Filenames.Vector := ["shop_c.ads",
                                                            "shop_c-binding.ads",
                                                            "shop_c-till.ads",
                                                            "shop_c-till-guards.ads",
                                                            "shop_cx.ads",           -- Not a child of 'shop_c'.
                                                            "other.ads",
                                                            "shop_c-old.ads",        -- Left from an earlier run.
                                                            "shop_c-till.adb",       -- Of the run.
                                                            "shop_c-binding.adb",    -- Left from an earlier run, beside a spec of this one,
                                                            "shop_c-old.adb"];       -- and beside one of the earlier.
      the_Plan :          Plan;
   begin
      save (Folder & "/shop.i",   "%module shop_c"         & LF
                                & "%import ""geo.i"""      & LF     -- Found from a '-I' folder.
                                & "%import ""base.i"""     & LF     -- Found beside it.
                                & "%import ""missing.i"""  & LF
                                & "%import ""nameless.i""" & LF     -- Which has no '%module', so no project.
                                & "%import ""stdio.h"""    & LF);   -- Not a module.

      save (scratch_Folder & "/geo/geo.i", "%module geo_c");
      save (Folder         & "/base.i",    "%module(directors=""1"") Base_C");     -- Whose project is named in lower case.
      save (Folder         & "/nameless.i", "%include ""x.h""");
      swig4ada_GUI.saved_Options.Options_are ("-outdir nameless_out", for_File => Folder & "/nameless.i");
      swig4ada_GUI.saved_Options.Options_are ("-outdir geo_out", for_File => scratch_Folder & "/geo/geo.i");

      for Each of Specs
      loop
         save (Folder & "/out/" & Each, "");
      end loop;

      -- Imports, of the wrapper and of the libraries, each once, and none of a spec which is
      -- not of the run.
      --
      save (Folder & "/out/shop_c-binding.ads",   "package shop_c.Binding is"                                      & LF
                                                & "   pragma Import (C, count, ""Ada_count"");"                    & LF
                                                & "   pragma import (CPP, counter, ""_ZN4shop7counterE"");"        & LF
                                                & "   pragma Import (CPP, Entity => Item);"                         & LF     -- Of no symbol.
                                                & "   pragma Import (C, bad, ""not a name"");"                     & LF
                                                & "   --  pragma Import (C, said, ""Ada_said"") is in a comment."   & LF
                                                & "end shop_c.Binding;"                                             & LF);
      save (Folder & "/out/shop_c-till.ads",      "with swig.std_Strings;"                                         & LF
                                                & "package shop_c.Till is"                                         & LF
                                                & "   pragma cpp_Constructor (construct, ""ada_new_Till_Till"");"   & LF
                                                & "   pragma Import (CPP, destruct_0, ""_ZN4shop4TillD1Ev"");"      & LF
                                                & "   pragma Import (CPP, destruct,   ""_ZN4shop4TillD1Ev"");"      & LF
                                                & "   pragma Import (CPP, unbound_virtual_1, ""unbound"");"         & LF     -- Which holds a place.
                                                & "   procedure peek (Self : in Item)"                              & LF     -- By an aspect.
                                                & "     with Import, Convention => CPP, External_Name => ""Ada_shop_Till_peek__SWIG_hidden_1"";" & LF
                                                & "   type Rec is null record with Convention => CPP;"              & LF
                                                & "end shop_c.Till;"                                                & LF);
      save (Folder & "/out/other.ads",            "   pragma Import (C, other, ""Ada_other"");"                    & LF);

      set_File_Last_Modify_Time_Stamp (Folder & "/out/shop_c-old.ads",     GM_Time_Of (2001, 1, 1, 0, 0, 0));
      set_File_Last_Modify_Time_Stamp (Folder & "/out/shop_c-old.adb",     GM_Time_Of (2001, 1, 1, 0, 0, 0));
      set_File_Last_Modify_Time_Stamp (Folder & "/out/shop_c-binding.adb", GM_Time_Of (2001, 1, 1, 0, 0, 0));

      the_Plan := to_Plan (Filename  => Folder & "/shop.i",
                           Options   => "-c++ -I../geo -DX=1 -UY -DY -U__SSE2__ -U__cplusplus -U__STDC__ -USWIG -std=c++17 -outdir out",
                           Messages  => Messages,
                           Since     => Since,
                           Support   => Support,
                           Libraries => "xml2 -L/opt/lib -lz libfoo.a /a/libbar.so -L../lib -L inc -l m -Wl,--as-needed");

      check  (to_String (the_Plan.Wrapper), Folder & "/shop_wrap.cxx");
      assert (the_Plan.is_CPP,   "the wrapper is of C++ ... failed !");

      assert (the_Plan.Switches = ["-I" & scratch_Folder & "/geo", "-DX=1", "-UY", "-DY", "-U__SSE2__", "-std=gnu++17", "-I" & Folder],
              "the switches of the wrapper, with each '-D' and '-U' in its order, but those of what swig4ada keeps ... failed !");

      for Each of swig4ada_GUI.Filenames.Vector' (["-std=c11", "-std=c95", "-std=c"])
      loop
         declare
            Plain_Plan : constant Plan := to_Plan (Filename  => Folder & "/shop.i",
                                                   Options   => Each,
                                                   Messages  => "",
                                                   Since     => Since,
                                                   Support   => Support,
                                                   Libraries => "");
         begin
            assert (Plain_Plan.Switches = (if Each = "-std=c11" then ["-std=gnu11", "-I" & Folder] else ["-I" & Folder]),
                    "the switches of the wrapper of C, given '" & Each & "' ... failed !");
            assert (not Plain_Plan.uses_Strings,   "no spec of a run which wrote none withs the strings ... failed !");
         end;
      end loop;

      assert (the_Plan.Libraries = ["-lxml2", "-L/opt/lib", "-lz", Folder & "/libfoo.a", "/a/libbar.so",     -- A bare name is of a library.
                                    "-L" & scratch_Folder & "/lib", "-L", Folder & "/inc", "-l", "m", "-Wl,--as-needed"],
              "the libraries ... failed !");

      assert (the_Plan.Imports = ["Ada_count", "_ZN4shop7counterE", "ada_new_Till_Till", "_ZN4shop4TillD1Ev",
                                  "Ada_shop_Till_peek__SWIG_hidden_1"],
              "the imports ... failed !");

      assert (the_Plan.Specs = ["shop_c-binding.ads", "shop_c-till-guards.ads", "shop_c-till.ads", "shop_c.ads"],
              "the specs ... failed !");
      assert (Natural (the_Plan.Checks.Length) = 1 and then the_Plan.Checks (1) = the_Plan.Specs,
              "the specs are checked by one unit ... failed !");
      assert (the_Plan.Bodies      = ["shop_c-till.adb"],      "the bodies ... failed !");
      assert (the_Plan.left_Bodies = ["shop_c-binding.adb"],   "the bodies left from an earlier run ... failed !");

      assert (the_Plan.Folders = [Folder & "/out", scratch_Folder & "/geo/geo_out", Folder, Folder & "/nameless_out", Support],
              "the folders of the specs ... failed !");

      check  (to_String (the_Plan.Name),    "shop_c");
      check  (to_String (the_Plan.Support), Support);
      assert (the_Plan.uses_Strings,   "a spec withs 'swig.std_Strings' ... failed !");

      assert (the_Plan.Projects = [scratch_Folder & "/geo/geo_out/geo_c.gpr", Folder & "/base_c.gpr"],
              "the projects of the modules ... failed !");

      check (binding_Project (the_Plan), Folder & "/out/shop_c.gpr");

      assert (written_Specs (Folder & "/shop.i", "-c++ -outdir out", Messages, Since)
              = [Folder & "/out/shop_c-binding.ads", Folder & "/out/shop_c-till-guards.ads", Folder & "/out/shop_c-till.ads", Folder & "/out/shop_c.ads"],
              "the specs written ... failed !");

      -- The comment of a header, of '-comments', may say anything.
      --
      save (Folder & "/out/shop_c-till.ads",   "package shop_c.Till is"                    & LF
                                             & "   --  Rings up, as 'with swig.std_Strings;'" & LF
                                             & "   --  with swig.std_Strings;"              & LF
                                             & "   --"                                      & LF
                                             & "   procedure ring;"                         & LF
                                             & "end shop_c.Till;"                           & LF);
      the_Plan := to_Plan (Folder & "/shop.i", "-c++ -outdir out", Messages, Since, Support, "");
      assert (not the_Plan.uses_Strings,   "a comment which names 'swig.std_Strings' is no 'with' of it ... failed !");

      save (Folder & "/out/shop_c-till.ads",   "private with swig.std_Strings;" & LF & "package shop_c.Till is end shop_c.Till;" & LF);
      the_Plan := to_Plan (Folder & "/shop.i", "-c++ -outdir out", Messages, Since, Support, "");
      assert (the_Plan.uses_Strings,   "a 'private with' of it ... failed !");

      save (Folder & "/out/shop_c-till.ads",   "   with Swig.STD_Strings ;" & LF & "package shop_c.Till is end shop_c.Till;" & LF);
      the_Plan := to_Plan (Folder & "/shop.i", "-c++ -outdir out", Messages, Since, Support, "");
      assert (the_Plan.uses_Strings,   "a 'with' of it, laid out otherwise, as by a pretty printer ... failed !");
   end Plan_Test;



   procedure project_Test
   is
      use ada.Strings.fixed;

      the_Plan : Plan;
   begin
      the_Plan.Folders := ["/a/out", "/b/my ""lib"""];

      check (project_Text (the_Plan),
               "project Check is"                                                                            & LF
             & "   for Languages   use (""Ada"");"                                                           & LF
             & "   for Source_Dirs use (""/a/out"","                                                         & LF
             & "                        ""/b/my """"lib"""""","                                              & LF
             & "                        ""."");"                                                             & LF
             & "   for Object_Dir  use ""objects"";"                                                         & LF
             &                                                                                                 LF
             & "   package Compiler is"                                                                      & LF
             & "      for Default_Switches (""Ada"") use (""-gnatc"", ""-gnat2022"", ""-gnatws"", ""-gnatef"");" & LF
             & "   end Compiler;"                                                                            & LF
             & "end Check;"                                                                                  & LF);

      the_Plan.Specs  := ["foo_c.ads", "foo_c-binding.ads", "foo_c-binding-inner.ads"];
      the_Plan.Checks := check_Units_of ("/a/out", the_Plan.Specs);     -- Which are not there, so taken to with nothing.

      assert (check_Count (the_Plan) = 1,   "the specs should be checked by one unit ... failed !");
      assert (check_File (1) = "swig4ada_gui_check_1.adb",   "the name of the file of the check unit ... failed !");

      check (check_Text (the_Plan, 1),
               "with foo_c;"                           & LF
             & "with foo_c.binding;"                   & LF
             & "with foo_c.binding.inner;"             & LF
             &                                           LF
             & "procedure swig4ada_gui_check_1 is"     & LF
             & "begin"                                 & LF
             & "   null;"                              & LF
             & "end swig4ada_gui_check_1;"             & LF);

      -- Where no spec's closure is larger than check_Size, each unit's is as large, so of
      -- specs which with nothing as many as check_Size, in their order.
      --
      the_Plan.Specs.clear;

      for Each in 1 .. 2 * check_Size + 1
      loop
         the_Plan.Specs.append (String' ("foo_c-p" & trim (Each'Image, ada.Strings.Left) & ".ads"));
      end loop;

      the_Plan.Checks := check_Units_of ("/a/out", the_Plan.Specs);

      assert (check_Count (the_Plan) = 3,   "the specs should be checked by three units ... failed !");
      assert (Index (check_Text (the_Plan, 2), "with foo_c.p" & trim (Natural'Image (check_Size),     ada.Strings.Left) & ";") = 0,
              "the second unit should not with the last spec of the first ... failed !");
      assert (Index (check_Text (the_Plan, 2), "with foo_c.p" & trim (Natural'Image (check_Size + 1), ada.Strings.Left) & ";" & LF) = 1,
              "the second unit should begin with the first spec after the first's ... failed !");
      assert (count (check_Text (the_Plan, 2), "with ") = check_Size,   "the second unit should with check_Size specs ... failed !");
      check (check_Text (the_Plan, 3),
               "with foo_c.p" & trim (Natural'Image (2 * check_Size + 1), ada.Strings.Left) & ";" & LF
             &                                           LF
             & "procedure swig4ada_gui_check_3 is"     & LF
             & "begin"                                 & LF
             & "   null;"                              & LF
             & "end swig4ada_gui_check_3;"             & LF);
   end project_Test;



   procedure check_Units_Test
   is
      Folder : constant String := scratch_Folder & "/check_units";
      Specs  : constant swig4ada_GUI.Filenames.Vector := ["foo_c.ads",
                                                          "foo_c-a.ads",
                                                          "foo_c-b.ads",
                                                          "foo_c-binding.ads",
                                                          "foo_c-c.ads",
                                                          "foo_c-c-inner.ads",
                                                          "foo_c-d.ads",
                                                          "foo_c-e.ads"];
      Units  : check_Units;
   begin
      save (Folder & "/foo_c.ads",          "package foo_c is end foo_c;" & LF);
      save (Folder & "/foo_c-a.ads",        "with Interfaces.C;" & LF & "package foo_c.A is end foo_c.A;" & LF);
      save (Folder & "/foo_c-b.ads",        "package foo_c.B is end foo_c.B;" & LF);
      save (Folder & "/foo_c-binding.ads",  "-- with foo_c.E;"                                         & LF     -- A comment.
                                          & "with foo_c.A;   use foo_c.A;"                             & LF
                                          & "private"                                                  & LF     -- Laid out otherwise.
                                          & "  with Foo_C.B ;"                                         & LF
                                          & "package foo_c.Binding is"                                 & LF
                                          & "   procedure f"                                           & LF
                                          & "     with Import, Convention => C, External_Name => ""f"";" & LF     -- An aspect.
                                          & "end foo_c.Binding;"                                       & LF);
      save (Folder & "/foo_c-c.ads",        "with foo_c.D, swig;" & LF & "package foo_c.C is end foo_c.C;" & LF);
      save (Folder & "/foo_c-c-inner.ads",  "package foo_c.C.Inner is end foo_c.C.Inner;" & LF);     -- A child of C.
      save (Folder & "/foo_c-d.ads",        "package foo_c.D is end foo_c.D;" & LF);
      save (Folder & "/foo_c-e.ads",        "limited with foo_c.C;" & LF & "package foo_c.E is end foo_c.E;" & LF);     -- Which analyses nothing.

      -- The closures: Binding's {Binding, A, B, foo_c} and C.Inner's {C.Inner, C, D, foo_c} of
      -- 4, the largest; C's {C, D, foo_c} of 3; A's, B's, D's and E's of 2 ({E, foo_c}, as its
      -- limited with is passed over), and foo_c's of 1. Binding begins a unit, and C.Inner, which
      -- would make it of 7, another, which C and D join, as they add nothing to it, and A and B
      -- the first; E adds one to either, so it joins the first, and foo_c, which adds nothing to
      -- either, the smaller.
      --
      Units := check_Units_of (Folder, Specs, Least => 5);
      assert (Natural (Units.Length) = 2,   "two units ... failed !");
      assert (Units (1) = swig4ada_GUI.Filenames.Vector'["foo_c-a.ads", "foo_c-b.ads", "foo_c-binding.ads", "foo_c-e.ads"],
              "the first unit is of Binding's closure, and E ... failed !");
      assert (Units (2) = swig4ada_GUI.Filenames.Vector'["foo_c.ads", "foo_c-c.ads", "foo_c-c-inner.ads", "foo_c-d.ads"],
              "the second of C.Inner's ... failed !");

      -- Where the Least is less than the largest closure, a unit may grow to that: E then joins
      -- neither, and foo_c joins it.
      --
      Units := check_Units_of (Folder, Specs, Least => 3);
      assert (Natural (Units.Length) = 3,   "three units ... failed !");
      assert (Units (1) = swig4ada_GUI.Filenames.Vector'["foo_c-a.ads", "foo_c-b.ads", "foo_c-binding.ads"],   "the first of three ... failed !");
      assert (Units (2) = swig4ada_GUI.Filenames.Vector'["foo_c-c.ads", "foo_c-c-inner.ads", "foo_c-d.ads"],   "the second of three ... failed !");
      assert (Units (3) = swig4ada_GUI.Filenames.Vector'["foo_c.ads", "foo_c-e.ads"],                          "the third of three ... failed !");

      -- Where the Least is larger than any closure, so that they fit in one.
      --
      Units := check_Units_of (Folder, Specs);
      assert (Natural (Units.Length) = 1,   "one unit, as the closures fit check_Size ... failed !");
      assert (Units (1) = Specs,   "of all the specs, in their order ... failed !");

      assert (check_Units_of (Folder, swig4ada_GUI.Filenames.Vectors.empty_Vector).is_Empty,   "no specs, no units ... failed !");
   end check_Units_Test;



   procedure binding_Project_Test
   is
      use ada.Strings.fixed;

      the_Plan : Plan;
   begin
      check (binding_Project (the_Plan), "");     -- It has no module.

      the_Plan.Name := to_unbounded_String ("foo_c");
      check (binding_Project (the_Plan), "");     -- Nor folders.

      the_Plan.Wrapper      := to_unbounded_String ("/a/my lib/shop_wrap.cxx");     -- Not beside the specs ('-o').
      the_Plan.is_CPP       := True;
      the_Plan.Switches     := ["-I/a/inc", "-DX=1", "-I/a/my lib"];
      the_Plan.Libraries    := ["-L/a/lib", "-lshop"];
      the_Plan.Specs        := ["shop_c-binding.ads", "shop_c.ads"];
      the_Plan.Bodies       := ["shop_c-binding.adb"];
      the_Plan.left_Bodies  := ["shop_c.adb"];     -- Which its spec does not allow.
      the_Plan.Folders      := ["/a/my lib/out", "/b/geo_out", "/s"];
      the_Plan.Name         := to_unbounded_String ("Shop_C");
      the_Plan.Support      := to_unbounded_String ("/s");
      the_Plan.Projects     := ["/b/geo_out/geo_c.gpr"];
      the_Plan.uses_Strings := True;

      check (binding_Project (the_Plan), "/a/my lib/out/shop_c.gpr");

      check (binding_Project_Text (the_Plan, Folder => "/d"),
               "-- Written by swig4ada-gui as the binding of 'Shop_C' compiles, and written again each time it does," & LF
             & "-- so a change to it is lost."                                                                        & LF
             & "--"                                                                                                   & LF
             & "-- It builds the binding as a library, for the project of a program to 'with', which is then"         & LF
             & "-- linked with the libraries which the binding was checked with. The library is static, but"          & LF
             & "-- where LIBRARY_TYPE is 'relocatable' or 'static-pic'."                                              & LF
             &                                                                                                          LF
             & "with ""/d/swig4ada_gui_support.gpr"";"                                                                & LF
             & "with ""/d/swig4ada_gui_strings.gpr"";"                                                                & LF
             & "with ""/b/geo_out/geo_c.gpr"";"                                                                       & LF
             &                                                                                                          LF
             & "library project Shop_C is"                                                                            & LF
             &                                                                                                          LF
             & "   for Languages    use (""Ada"", ""C++"");"                                                          & LF
             & "   for Source_Dirs  use (""."","                                                                      & LF
             & "                         ""/a/my lib"");"                                                             & LF
             & "   for Source_Files use (""shop_wrap.cxx"","                                                          & LF
             & "                         ""shop_c-binding.ads"","                                                     & LF
             & "                         ""shop_c.ads"","                                                             & LF
             & "                         ""shop_c-binding.adb"");"                                                    & LF
             &                                                                                                          LF
             & "   for Library_Name use ""shop_c"";"                                                                  & LF
             & "   for Library_Kind use swig4ada_GUI_Support.Kind;"                                                   & LF
             & "   for Object_Dir   use ""build/shop_c/"" & swig4ada_GUI_Support.Kind & ""/objects"";"                & LF
             & "   for Library_Dir  use ""build/shop_c/"" & swig4ada_GUI_Support.Kind & ""/lib"";"                    & LF
             &                                                                                                          LF
             & "   package Naming is"                                                                                 & LF
             & "      for Body_Suffix (""C++"") use "".cxx"";"                                                        & LF
             & "   end Naming;"                                                                                       & LF
             &                                                                                                          LF
             & "   package Compiler is"                                                                               & LF
             & "      for Default_Switches (""Ada"") use (""-gnat2022"", ""-gnatws"");"                               & LF
             & "      for Default_Switches (""C++"") use (""-w"","                                                    & LF
             & "                                        ""-fno-access-control"","                                     & LF
             & "                                        ""-I/a/inc"","                                                & LF
             & "                                        ""-DX=1"","                                                   & LF
             & "                                        ""-I/a/my lib"");"                                            & LF
             & "   end Compiler;"                                                                                     & LF
             &                                                                                                          LF
             & "   package Linker is"                                                                                 & LF
             & "      for Linker_Options use (""-L/a/lib"","                                                          & LF
             & "                              ""-lshop"");"                                                           & LF
             & "   end Linker;"                                                                                       & LF
             &                                                                                                          LF
             & "end Shop_C;"                                                                                          & LF);

      -- Of C, beside its specs, with no libraries, nor strings, nor modules.
      --
      the_Plan.Wrapper      := to_unbounded_String ("/a/out/foo_wrap.c");
      the_Plan.is_CPP       := False;
      the_Plan.Switches     := ["-I/a"];
      the_Plan.Libraries    := [];
      the_Plan.Specs        := ["foo_c.ads"];
      the_Plan.Bodies       := [];
      the_Plan.left_Bodies  := [];
      the_Plan.Folders      := ["/a/out", "/s"];
      the_Plan.Name         := to_unbounded_String ("foo_c");
      the_Plan.Projects     := [];
      the_Plan.uses_Strings := False;

      declare
         Text : constant String := binding_Project_Text (the_Plan, Folder => "/my ""data""");


         procedure has (Part : in String;   Wanted : in Boolean := True)
         is
         begin
            assert ((Index (Text, Part) /= 0) = Wanted,   "'" & Part & "' should" & (if Wanted then "" else " not") & " be in '" & Text & "' ... failed !");
         end has;

      begin
         has ("-- It builds the binding as a library, for the project of a program to 'with'. The binding was" & LF
            & "-- checked without its libraries, so that project must give them, else give them beside" & LF);
         has ("with ""/my """"data""""/swig4ada_gui_support.gpr"";" & LF & LF & "library project foo_c is");
         has ("swig4ada_gui_strings", Wanted => False);
         has ("   for Languages    use (""Ada"", ""C"");");
         has ("   for Source_Dirs  use (""."");");
         has ("   for Source_Files use (""foo_wrap.c""," & LF & "                         ""foo_c.ads"");");
         has ("      for Body_Suffix (""C"") use "".c"";");
         has ("      for Default_Switches (""C"")   use (""-w""," & LF & "                                        ""-I/a"");");
         has ("package Linker", Wanted => False);
         has ("   end Compiler;" & LF & LF & "end foo_c;" & LF);
      end;

      -- Where the support packages are those of the crate 'swig4ada_support', its project is
      -- withed by name, in place of those of the Folder, the strings' too, as it has them, and the
      -- library is static, as the crate's project is no library.
      --
      the_Plan.Crate        := True;
      the_Plan.uses_Strings := True;

      declare
         Text : constant String := binding_Project_Text (the_Plan, Folder => "/d");


         procedure has (Part : in String;   Wanted : in Boolean := True)
         is
         begin
            assert ((Index (Text, Part) /= 0) = Wanted,   "'" & Part & "' should" & (if Wanted then "" else " not") & " be in '" & Text & "' ... failed !");
         end has;

      begin
         has ("-- It builds the binding as a static library, for the project of a program to 'with'. The" & LF
            & "-- binding was checked without its libraries, so that project must give them, else give them" & LF
            & "-- beside Compile, and this is written with them." & LF
            & "--" & LF
            & "-- Its support packages are those of the crate 'swig4ada_support' of Alire, on which the" & LF);
         has ("LIBRARY_TYPE", Wanted => False);
         has (LF & LF & "with ""swig4ada_support"";" & LF & LF & "library project foo_c is");
         has ("/d/",                  Wanted => False);
         has ("swig4ada_GUI_Support", Wanted => False);
         has ("   for Library_Kind use ""static"";" & LF
            & "   for Object_Dir   use ""build/foo_c/static/objects"";" & LF
            & "   for Library_Dir  use ""build/foo_c/static/lib"";" & LF);
      end;

      the_Plan.Libraries := ["-lm"];

      assert (Index (binding_Project_Text (the_Plan, Folder => "/d"),
                     "-- It builds the binding as a static library, for the project of a program to 'with', which" & LF
                   & "-- is then linked with the libraries which the binding was checked with." & LF
                   & "--" & LF) /= 0,
              "the crate's binding with libraries should say so ... failed !");

      the_Plan.Crate        := False;
      the_Plan.uses_Strings := False;
      the_Plan.Libraries    := [];
      the_Plan.Wrapper      := to_unbounded_String ("/a/out.d/wrapper");     -- With no suffix, though its folder has a dot.

      assert (Index (binding_Project_Text (the_Plan, Folder => "/d"), "package Naming") = 0,   "a wrapper with no suffix has no naming ... failed !");
   end binding_Project_Test;



   procedure support_Project_Test
   is
      Folder   : constant String := scratch_Folder & "/support";
      Data     : constant String := scratch_Folder & "/data";
      the_Plan :          Plan;
   begin
      for Each of swig4ada_GUI.Filenames.Vector' (["swig.ads", "swig.adb", "swig-pointers.ads", "swig-guards.adb", "swig-std_strings.ads",
                                                  "swigx.ads",               -- Not of a child.
                                                  "swig-.ads",
                                                  "swig-pointers.ads-orig",
                                                  "other.ads"])
      loop
         save (Folder & "/" & Each, "");
      end loop;

      assert (support_Sources (Folder) = ["swig-guards.adb", "swig-pointers.ads", "swig-std_strings.ads", "swig.adb", "swig.ads"],
              "the support packages ... failed !");
      assert (support_Sources (scratch_Folder & "/none").is_Empty,   "a folder which is not there has none ... failed !");

      check (support_Project_Text ("/s ""x""", ["swig-exceptions.adb", "swig-std_strings.ads", "swig.ads"]),
               "-- Written by swig4ada-gui with the projects of the bindings which it writes, each of which withs it," & LF
             & "-- so a change to it is lost."                                                                         & LF
             & "--"                                                                                                    & LF
             & "-- It builds swig4ada's support packages, but 'swig.std_Strings', as a library: one for all the"       & LF
             & "-- bindings, as a program which uses two must have them once. The library is static, but where"        & LF
             & "-- LIBRARY_TYPE is 'relocatable' or 'static-pic', as is each binding's."                               & LF
             &                                                                                                           LF
             & "-- It is named apart from the project of the crate 'swig4ada_support' of Alire, which has the"      & LF
             & "-- same packages, but is no library."                                                                  & LF
             &                                                                                                           LF
             & "library project swig4ada_GUI_Support is"                                                               & LF
             &                                                                                                           LF
             & "   type Library_Kinds is (""static"", ""static-pic"", ""relocatable"");"                               & LF
             & "   Kind : Library_Kinds := external (""LIBRARY_TYPE"", ""static"");"                                   & LF
             &                                                                                                           LF
             & "   for Languages    use (""Ada"");"                                                                    & LF
             & "   for Source_Dirs  use (""/s """"x"""""");"                                                           & LF
             & "   for Source_Files use (""swig-exceptions.adb"","                                                     & LF
             & "                         ""swig.ads"");"                                                               & LF
             &                                                                                                           LF
             & "   for Library_Name use ""swig4ada_gui_support"";"                                                     & LF
             & "   for Library_Kind use Kind;"                                                                         & LF
             & "   for Object_Dir   use ""build/swig4ada_gui_support/"" & Kind & ""/objects"";"                        & LF
             & "   for Library_Dir  use ""build/swig4ada_gui_support/"" & Kind & ""/lib"";"                            & LF
             &                                                                                                           LF
             & "   package Compiler is"                                                                                & LF
             & "      for Default_Switches (""Ada"") use (""-gnat2022"", ""-gnatws"");"                                & LF
             & "   end Compiler;"                                                                                      & LF
             &                                                                                                           LF
             & "end swig4ada_GUI_Support;"                                                                             & LF);

      check (strings_Project_Text ("/s", ["swig-exceptions.adb", "swig-std_strings.ads", "swig.ads"]),
               "-- Written by swig4ada-gui with the projects of the bindings which it writes, each of which withs it"  & LF
             & "-- where it uses 'std::string', so a change to it is lost."                                            & LF
             & "--"                                                                                                    & LF
             & "-- It builds 'swig.std_Strings' as a library of its own, as it calls functions which only the wrapper" & LF
             & "-- of a binding of C++ which uses 'std::string' has, so that a program which has none may be linked"   & LF
             & "-- with a shared library of the other support packages."                                               & LF
             &                                                                                                           LF
             & "with ""swig4ada_gui_support"";"                                                                        & LF
             &                                                                                                           LF
             & "library project swig4ada_GUI_Strings is"                                                               & LF
             &                                                                                                           LF
             & "   for Languages    use (""Ada"");"                                                                    & LF
             & "   for Source_Dirs  use (""/s"");"                                                                     & LF
             & "   for Source_Files use (""swig-std_strings.ads"");"                                                   & LF
             &                                                                                                           LF
             & "   for Library_Name use ""swig4ada_gui_strings"";"                                                     & LF
             & "   for Library_Kind use swig4ada_GUI_Support.Kind;"                                                    & LF
             & "   for Object_Dir   use ""build/swig4ada_gui_strings/"" & swig4ada_GUI_Support.Kind & ""/objects"";"   & LF
             & "   for Library_Dir  use ""build/swig4ada_gui_strings/"" & swig4ada_GUI_Support.Kind & ""/lib"";"       & LF
             &                                                                                                           LF
             & "   package Compiler renames swig4ada_GUI_Support.Compiler;"                                            & LF
             &                                                                                                           LF
             & "end swig4ada_GUI_Strings;"                                                                             & LF);

      -- Written, and written again, but not over the user's own, nor of a binding with no module.
      --
      save (scratch_Folder & "/out/foo_c.ads", "");     -- As the run wrote it.

      the_Plan.Wrapper := to_unbounded_String (scratch_Folder & "/out/foo_wrap.c");
      the_Plan.Specs   := ["foo_c.ads"];
      the_Plan.Folders := [scratch_Folder & "/out", Folder];
      the_Plan.Support := to_unbounded_String (Folder);

      assert (not write_Projects (the_Plan, Data),   "a binding with no module has no project ... failed !");
      assert (not ada.Directories.exists (Data),     "nothing should be written for it ... failed !");

      the_Plan.Name := to_unbounded_String ("foo_c");

      assert (write_Projects (the_Plan, Data),   "the projects should be written ... failed !");
      check  (swig4ada_GUI.text_File.load (scratch_Folder & "/out/foo_c.gpr"),   binding_Project_Text (the_Plan, Data));
      check  (swig4ada_GUI.text_File.load (Data & "/swig4ada_gui_support.gpr"),  support_Project_Text (Folder, support_Sources (Folder)));
      check  (swig4ada_GUI.text_File.load (Data & "/swig4ada_gui_strings.gpr"),  strings_Project_Text (Folder, support_Sources (Folder)));
      assert (is_Written (swig4ada_GUI.text_File.load (scratch_Folder & "/out/foo_c.gpr")),   "it should be one which is written ... failed !");

      the_Plan.Libraries := ["-lm"];

      assert (write_Projects (the_Plan, Data),   "the projects should be written again ... failed !");
      check  (swig4ada_GUI.text_File.load (scratch_Folder & "/out/foo_c.gpr"),   binding_Project_Text (the_Plan, Data));

      save   (scratch_Folder & "/out/foo_c.gpr", "-- Mine." & LF & "project foo_c is" & LF & "end foo_c;" & LF);
      assert (not is_Written (swig4ada_GUI.text_File.load (scratch_Folder & "/out/foo_c.gpr")),   "the user's own is not one which is written ... failed !");
      assert (not write_Projects (the_Plan, Data),   "the user's own project should not be written over ... failed !");
      check  (swig4ada_GUI.text_File.load (scratch_Folder & "/out/foo_c.gpr"), "-- Mine." & LF & "project foo_c is" & LF & "end foo_c;" & LF);

      -- No project of the strings where the support packages have none.
      --
      ada.Directories.delete_File (Folder & "/swig-std_strings.ads");
      ada.Directories.delete_File (Data   & "/swig4ada_gui_strings.gpr");
      ada.Directories.delete_File (scratch_Folder & "/out/foo_c.gpr");

      assert (write_Projects (the_Plan, Data),                                   "the projects should be written once more ... failed !");
      assert (not ada.Directories.exists (Data & "/swig4ada_gui_strings.gpr"),   "there should be no project of the strings ... failed !");

      -- None of the support packages where they are those of the crate, whose project the
      -- binding's withs.
      --
      ada.Directories.delete_Tree (Data);
      the_Plan.Crate := True;

      assert (write_Projects (the_Plan, Data),   "the binding's project should be written ... failed !");
      check  (swig4ada_GUI.text_File.load (scratch_Folder & "/out/foo_c.gpr"),   binding_Project_Text (the_Plan, Data));
      assert (not ada.Directories.exists (Data),   "no project of the support packages should be written ... failed !");
   end support_Project_Test;



   procedure support_Within_Test
   --
   -- The folder of the support packages may be chosen as the folder which has them, as the root
   -- of swig4ada's sources, which has them in 'swig4ada_support/source' (alone since swig4ada
   -- a903b84a), or as the folder of the crate 'swig4ada_support', which has them in 'source'.
   --
   is
      Root  : constant String := scratch_Folder & "/swig4ada";
      Crate : constant String := scratch_Folder & "/swig4ada_support_1.0.0";
      Old   : constant String := scratch_Folder & "/old_swig4ada";
      Both  : constant String := scratch_Folder & "/both_swig4ada";
      Spec  : constant String := "package swig is" & LF & "end swig;" & LF;
   begin
      save (Root  & "/swig4ada_support/source/swig.ads", Spec);
      save (Crate & "/source/swig.ads",                  Spec);
      save (Old   & "/swig.ads",                         Spec);
      save (Both  & "/swig.ads",                         Spec);
      save (Both  & "/swig4ada_support/source/swig.ads", Spec);
      save (scratch_Folder & "/none/swig4ada_support/source/swig.adb", Spec);

      check (support_Within (Root & "/swig4ada_support/source"), Root & "/swig4ada_support/source");
      check (support_Within (Root),                              Root & "/swig4ada_support/source");
      check (support_Within (Crate),                             Crate & "/source");
      check (support_Within (Old),                               Old);                               -- A root before 2026-12-28.
      check (support_Within (Both),                              Both);                              -- One until a903b84a, the same files twice.
      check (support_Within (scratch_Folder & "/none"),          "");
      check (support_Within (scratch_Folder & "/gone"),          "");
      check (support_Within (""),                                "");
   end support_Within_Test;



   procedure crate_Support_Test
   --
   -- Where Alire provides the crate 'swig4ada_support', as under 'alr run', its packages are
   -- those of its folder 'source', and a plan of that folder is of the crate.
   --
   is
      Variable : constant String := "SWIG4ADA_SUPPORT_ALIRE_PREFIX";
      Prior    : constant String  := ada.environment_Variables.Value  (Variable, Default => "");
      was_Set  : constant Boolean := ada.environment_Variables.exists (Variable);
      Crate    : constant String  := scratch_Folder & "/crate";
      Folder   : constant String  := scratch_Folder & "/lib";
   begin
      save (Folder & "/foo.i", "%module foo_c" & LF);

      ada.environment_Variables.clear (Variable);
      check (crate_Support, "");

      ada.environment_Variables.set (Variable, Crate);
      check (crate_Support, "");     -- As the folder is not there.

      save  (Crate & "/source/swig.ads", "package swig is" & LF & "end swig;" & LF);
      check (crate_Support, "");     -- As it has no project.

      save  (Crate & "/swig4ada_support.gpr", "project swig4ada_Support is" & LF & "end swig4ada_Support;" & LF);
      check (crate_Support, Crate & "/source");

      assert (to_Plan (Folder & "/foo.i", "", "", ada.Calendar.Clock, crate_Support, "").Crate,
              "a plan of the crate's packages should be of the crate ... failed !");
      assert (not to_Plan (Folder & "/foo.i", "", "", ada.Calendar.Clock, scratch_Folder & "/support", "").Crate,
              "a plan of other packages should not be of the crate ... failed !");
      assert (not to_Plan (Folder & "/foo.i", "", "", ada.Calendar.Clock, "", "").Crate,
              "a plan of no packages should not be of the crate ... failed !");

      if was_Set
      then   ada.environment_Variables.set   (Variable, Prior);
      else   ada.environment_Variables.clear (Variable);
      end if;

   exception
      when others =>
         if was_Set
         then   ada.environment_Variables.set   (Variable, Prior);
         else   ada.environment_Variables.clear (Variable);
         end if;

         raise;
   end crate_Support_Test;



   procedure Commands_Test
   is
      the_Plan : Plan;
   begin
      the_Plan.Wrapper  := to_unbounded_String ("/a/my lib/foo_wrap.c");
      the_Plan.Switches := ["-I/a/inc", "-DX=1", "-I/a/my lib"];

      check (Command (the_Plan, compile_Wrapper, Project => "/t/check.gpr"),
             "env LC_ALL=C gcc -c -w -fPIC -fdiagnostics-plain-output -I/a/inc -DX=1 ""-I/a/my lib"" ""/a/my lib/foo_wrap.c"" -o wrapper.o");
      check (Command (the_Plan, link_Wrapper,    Project => "/t/check.gpr"), "");     -- No libraries are given.
      check (Command (the_Plan, compile_Specs,   Project => "/t/check.gpr"), "");     -- Nor specs.

      the_Plan.is_CPP    := True;
      the_Plan.Specs     := ["foo_c.ads", "foo_c-binding.ads"];
      the_Plan.Checks    := check_Units_of ("/a/my lib", the_Plan.Specs);
      the_Plan.Libraries := ["-L/a/my lib", "-lfoo"];

      check (Command (the_Plan, compile_Wrapper, Project => "/t/check.gpr"),
             "env LC_ALL=C g++ -fno-access-control -c -w -fPIC -fdiagnostics-plain-output -I/a/inc -DX=1 ""-I/a/my lib"" ""/a/my lib/foo_wrap.c"" -o wrapper.o");
      check (Command (the_Plan, link_Wrapper,    Project => "/t/check.gpr"),
             "env LC_ALL=C g++ -shared -Wl,--no-undefined -o wrapper.so wrapper.o ""-L/a/my lib"" -lfoo");
      check (Command (the_Plan, compile_Specs,   Project => "/t/check.gpr"),
               "sh -c 'out=$(env LC_ALL=C gprbuild -q -c -u -k -j0 -P ""$0"" swig4ada_gui_check_1.adb 2>&1) && exit 0;"
             & " case $out in *swig4ada_gui_check_*.adb:*) exec env LC_ALL=C gprbuild -q -c -u -k -j0 -P ""$0"" ""$@"";; esac;"
             & " printf ""%s\n"" ""$out""; exit 1' /t/check.gpr foo_c.ads foo_c-binding.ads");
      check (Command (the_Plan, compile_Imports, Project => "/t/check.gpr"), "");     -- The specs import nothing.

      -- The bodies beside the check units, as no unit withs a body, and with the specs where
      -- each is compiled by itself.
      --
      the_Plan.Bodies      := ["foo_c-binding.adb"];
      the_Plan.left_Bodies := ["foo_c.adb"];

      check (Command (the_Plan, compile_Specs,   Project => "/t/check.gpr"),
               "sh -c 'out=$(env LC_ALL=C gprbuild -q -c -u -k -j0 -P ""$0"" swig4ada_gui_check_1.adb foo_c-binding.adb foo_c.adb 2>&1) && exit 0;"
             & " case $out in *swig4ada_gui_check_*.adb:*) exec env LC_ALL=C gprbuild -q -c -u -k -j0 -P ""$0"" ""$@"";; esac;"
             & " printf ""%s\n"" ""$out""; exit 1' /t/check.gpr foo_c.ads foo_c-binding.ads foo_c-binding.adb foo_c.adb");

      the_Plan.Bodies.clear;
      the_Plan.left_Bodies.clear;

      the_Plan.Imports := ["Ada_f", "_ZN3foo1xE"];

      check (Command (the_Plan, compile_Imports, Project => "/t/check.gpr"),
             "env LC_ALL=C gcc -c -w imports.c -o imports.o");
      check (Command (the_Plan, link_Wrapper,    Project => "/t/check.gpr"),
             "env LC_ALL=C g++ -shared -Wl,--no-undefined -o wrapper.so wrapper.o imports.o ""-L/a/my lib"" -lfoo");

      check (imports_Text (the_Plan),
               "/* Refers to each symbol which the specs of the binding import, so that the linker tells of any which is not there. */" & LF
             &                                                                                                                         LF
             & "extern char Ada_f;"                                                                                                    & LF
             & "extern char _ZN3foo1xE;"                                                                                               & LF
             &                                                                                                                         LF
             & "void *swig4ada_gui_imports[] ="                                                                                       & LF
             & "{"                                                                                                                     & LF
             & "   &Ada_f,"                                                                                                            & LF
             & "   &_ZN3foo1xE,"                                                                                                       & LF
             & "};"                                                                                                                    & LF);

      the_Plan.Libraries.clear;     -- So it is not linked.

      check (Command (the_Plan, compile_Imports, Project => "/t/check.gpr"), "");
   end Commands_Test;



   procedure Errors_Test
   is
      Output : constant String :=   "/a/lib/foo_wrap.c:1:14: error: expected expression before ';' token"   & LF
                                  & "/a/lib/foo_c.ads:2:22: error: expected type ""Standard.Integer"""     & LF
                                  & "/a/lib/foo_c.ads:2:22: error: found a string type"                     & LF
                                  & "   compilation of foo_c.ads failed"                                     & LF
                                  & "/a/lib/foo_c.ads:2:22: error: expected type ""Standard.Integer"""     & LF     -- Again, of a spec which uses it.
                                  & "/a/lib/foo_c.ads:2:22: error: found a string type"                     & LF
                                  & "   compilation of foo_c-binding.ads failed"                             & LF
                                  &                                                                           LF
                                  & "/a/lib2/x.ads:1:1: fatal error: not in the folder"                      & LF
                                  & "gprbuild: *** compilation phase failed";
      Errors : constant String := Errors_in (Output, Folder => "/a/lib");
   begin
      check (Errors,   "foo_wrap.c:1:14: error: expected expression before ';' token"   & LF
                     & "foo_c.ads:2:22: error: expected type ""Standard.Integer"""     & LF
                     & "foo_c.ads:2:22: error: found a string type"                     & LF
                     & "/a/lib2/x.ads:1:1: fatal error: not in the folder"              & LF);

      assert (error_Count (Errors) = 4,   "the errors are counted as" & error_Count (Errors)'Image & " ... failed !");
      assert (error_Count ("")     = 0,   "no errors should be counted ... failed !");

      -- A body which an earlier run left beside a spec which allows none ('-thicken').
      --
      check (left_Body ("out/geo_c-circle.adb:4:01: error: spec of this package does not allow a body"),          "out/geo_c-circle.adb");
      check (left_Body ("/a/b c/geo_c.adb:5:01: error: spec of this package does not allow a body"),              "/a/b c/geo_c.adb");
      check (left_Body ("geo_c.adb:4:01: error: either remove the body or add pragma Elaborate_Body in the spec"), "");     -- Its second line.
      check (left_Body ("geo_c.ads:4:01: error: spec of this package does not allow a body"),                     "");     -- Not of a body.
      check (left_Body ("geo_c.adb:x:01: error: spec of this package does not allow a body"),                     "");
      check (left_Body (": error: spec of this package does not allow a body"),                                   "");
      check (left_Body ("geo_c.adb:4:01: error: spec of this package does not allow a body, as"),                 "");
   end Errors_Test;



   procedure Missing_Test
   --
   -- Of the symbols which the linker tells are not in the libraries.
   --
   is
      Output : constant String :=   "/usr/bin/ld: wrapper.o: in function `Ada_f':"                            & LF
                                  & "/a/lib/foo_wrap.c:(.text+0xc3): undefined reference to `f'"             & LF
                                  & "/usr/bin/ld: wrapper.o: in function `Ada_g':"                            & LF
                                  & "/a/lib/foo_wrap.c:(.text+0xee): undefined reference to `ns::g(int) const'" & LF
                                  & "/a/lib/foo_wrap.c:(.text+0xf4): undefined reference to `f'"             & LF     -- Again, from elsewhere.
                                  & "collect2: error: ld returned 1 exit status"                              & LF;
      Errors : constant String := Errors_in (Output, Folder => "/a/lib");
   begin
      check (Errors,   "/usr/bin/ld: wrapper.o: in function `Ada_f':"                       & LF
                     & "foo_wrap.c:(.text+0xc3): undefined reference to `f'"                & LF
                     & "/usr/bin/ld: wrapper.o: in function `Ada_g':"                       & LF
                     & "foo_wrap.c:(.text+0xee): undefined reference to `ns::g(int) const'" & LF
                     & "foo_wrap.c:(.text+0xf4): undefined reference to `f'"                & LF);

      check (missing_Symbol ("foo_wrap.c:(.text+0xc3): undefined reference to `f'"),             "f");
      check (missing_Symbol ("foo_wrap.c:(.text+0xc3): undefined reference to 'ns::g() const'"), "ns::g() const");     -- As newer linkers quote.
      check (missing_Symbol ("/usr/bin/ld: wrapper.o: in function `Ada_f':"),                    "");

      check (referring_Function ("/usr/bin/ld: wrapper.o: in function `upb_gmalloc':"),                 "upb_gmalloc");
      check (referring_Function ("/usr/bin/ld: wrapper.o: in function 'ns::C::C(char const*, int)':"),   "ns::C::C(char const*, int)");     -- As newer linkers quote.
      check (referring_Function ("foo_wrap.c:(.text+0xc3): undefined reference to `f'"),                "");
      check (referring_Function ("foo_wrap.c: In function 'Ada_f':"),                                   "");     -- Of the compiler.

      assert (missing_Count (Errors) = 2,   "the missing symbols are counted as" & missing_Count (Errors)'Image & " ... failed !");
      assert (error_Count   (Errors) = 0,   "a missing symbol is not an error of a compiler ... failed !");

      assert (    is_Error ("foo_wrap.c:(.text+0xc3): undefined reference to `f'"),   "a missing symbol is an error ... failed !");
      assert (    is_Error ("foo.ads:2:22: error: found a string type"),              "an error of a compiler is one ... failed !");
      assert (not is_Error ("/usr/bin/ld: wrapper.o: in function `Ada_f':"),          "the function which uses it is not ... failed !");
      assert (    is_Error ("/usr/bin/ld: cannot find -lfoo: No such file or directory"), "a library which is not found is an error ... failed !");
   end Missing_Test;



   procedure Undeclared_Test
   --
   -- Of what the wrapper uses which the compiler tells is not declared, as gcc and g++ 16 word it.
   --
   is
   begin
      check (undeclared_Name ("foo_wrap.c:12:28: error: implicit declaration of function 'f' [-Wimplicit-function-declaration]"),  "f");
      check (undeclared_Name ("/a/foo_wrap.c:12:28: error: implicit declaration of function 'f'; did you mean 'Ada_f'? [-Wimplicit-function-declaration]"), "f");
      check (undeclared_Name ("foo_wrap.c:2:33: error: 'count' undeclared (first use in this function)"),                       "count");     -- A variable,
      check (undeclared_Name ("foo_wrap.c:2:33: error: 'count' undeclared here (not in a function)"),                           "count");
      check (undeclared_Name ("foo_wrap.cxx:2:39: error: 'f' was not declared in this scope"),                                   "f");         -- and of g++.
      check (undeclared_Name ("foo_wrap.cxx:2:39: error: 'f' was not declared in this scope; did you mean 'Ada_f'?"),            "f");
      check (undeclared_Name ("foo_wrap.cxx:3:33: error: 'g' is not a member of 'geo'"),                                         "geo::g");
      check (undeclared_Name ("foo_wrap.cxx:3:33: error: 'g' is not a member of 'geo::Circle'; did you mean 'h'?"),              "geo::Circle::g");
      check (undeclared_Name ("foo_wrap.cxx:5:30: error: '::k' has not been declared"),                                          "k");
      check (undeclared_Name ("foo_wrap.cxx:4:35: error: 'struct geo::C' has no member named 'h'"),                              "geo::C::h");
      check (undeclared_Name ("foo_wrap.cxx:4:35: error: 'class geo::C' has no member named 'h'; did you mean 'g'?"),            "geo::C::h");
      check (undeclared_Name ("foo_wrap.c:4:35: error: 'Shape' {aka 'struct shape'} has no member named 'h'"),                   "Shape::h");
      check (undeclared_Name ("foo_wrap.c:4:35: error: 'swig_ada_layout_1' {aka 'shape_api'} has no member named 'h'"),          "shape_api::h");     -- Not the wrapper's own name,
      check (undeclared_Name ("foo_wrap.c:4:35: error: 'swig_ada_layout_1' {aka 'struct shape'} has no member named 'h'"),       "shape::h");
      check (undeclared_Name ("foo_wrap.c:4:35: error: 'swig_ada_layout_1' has no member named 'h'"),                            "");
      check (undeclared_Name ("foo_wrap.cpp:3:33: error: 'g' is not a member of 'geo'"),                                         "geo::g");

      check (undeclared_Name ("foo_wrap.cxx:5:30: error: 'geo' has not been declared"),                                          "");     -- Not a namespace,

      check (undeclared_Scope ("foo_wrap.cxx:5:30: error: 'boost::tt_align_ns' has not been declared"),                          "boost::tt_align_ns");     -- Which this takes,
      check (undeclared_Scope ("foo_wrap.cxx:5:30: error: 'geo' has not been declared"),                                          "geo");
      check (undeclared_Scope ("foo_wrap.cxx:5:30: error: '::k' has not been declared"),                                          "");     -- but not '::k',
      check (undeclared_Scope ("foo_wrap.cxx:5:30: error: 'std::ranges' has not been declared"),                                 "");     -- nor one of the library,
      check (undeclared_Scope ("/usr/include/foo.h:5:30: error: 'geo' has not been declared"),                                   "");     -- nor of a header,
      check (undeclared_Scope ("foo_wrap.cxx:5:30: error: 'geo' was not declared in this scope"),                                "");     -- nor another error.

      check (unknown_Name ("/x/b.h:54:17: error: 'db_container' does not name a type"),                                         "db_container");     -- Of a header, as it has it,
      check (unknown_Name ("/x/b.h:5:3: error: 'buffer_iterator' does not name a type; did you mean 'is_buffer_iterator'?"),    "buffer_iterator");
      check (unknown_Name ("/x/r.hpp:42:7: error: 'socket_base' has not been declared; did you mean 'socket_type'? [-Wtemplate-body]"),
                                                                                                                                 "socket_base");
      check (unknown_Name ("/x/f.hpp:19:5: error: 'reference_wrapper' was not declared in this scope"),                        "reference_wrapper");
      check (unknown_Name ("/x/t.hpp:9:5: error: '::k' has not been declared"),                                                 "k");
      check (unknown_Name ("/x/g.hpp:64:33: error: 'remove_cv' in namespace 'boost' does not name a template type [-Wtemplate-body]"),
                                                                                                                                 "boost::remove_cv");     -- or in the scope which g++ tells,
      check (unknown_Name ("/x/i.hpp:66:29: error: 'buffer_sequence_begin' is not a member of 'boost::asio'"),                "boost::asio::buffer_sequence_begin");
      check (unknown_Name ("/x/t.hpp:9:5: error: 'is_integral_v' is not a member of 'std'; did you mean 'is_integral'?"),      "");     -- but not one of the library,
      check (unknown_Name ("/x/t.hpp:9:5: error: 'iota' in namespace 'std' does not name a type"),                              "");
      check (unknown_Name ("/x/t.hpp:9:5: error: 'g' is not a member of 'std::vector<int>'"),                                   "");
      check (unknown_Name ("/x/t.hpp:9:5: error: 'type' in 'struct geo::S<int>' does not name a type"),                         "");     -- nor a member of a class,
      check (unknown_Name ("/x/t.hpp:9:5: error: 'operator<' was not declared in this scope"),                                   "");     -- nor what is no name,
      check (unknown_Name ("foo_wrap.cxx:2:5: error: 'T' does not name a type"),                                                "");     -- nor of the wrapper,
      check (unknown_Name ("/x/t.hpp:9:5: warning: 'T' does not name a type"),                                                  "");     -- nor what is not an error,
      check (unknown_Name ("/x/t.hpp:9:5: error: 'T' is not a class template"),                                                  "");     -- or of another kind.
      check (unknown_Name (""),                                                                                                 "");

      check (undeclared_Name ("foo_wrap.cxx:3:33: error: 'string_view' is not a member of 'std'"),                               "");     -- nor one of the library,
      check (undeclared_Name ("foo_wrap.cxx:3:33: error: 'g' is not a member of 'std::vector<int>'"),                           "");
      check (undeclared_Name ("/usr/include/foo.h:12:28: error: implicit declaration of function 'f'"),                          "");     -- nor of a header,
      check (undeclared_Name ("/usr/include/foo.h:12:28: error: implicit declaration of function 'f'", in_Header => True),      "f");    -- unless it is asked for.

      check (expanded_Macro ("d_wrap.c:18512:17: note: in expansion of macro 'zendlex'"),                                       "zendlex");     -- The macro which the wrapper expands,
      check (expanded_Macro ("/a/d_wrap.cxx:18:7: note: in expansion of macro 'zendlex'"),                                      "zendlex");
      check (expanded_Macro ("/usr/include/php/main/php.h:30:1: note: in expansion of macro 'zendlex'"),                       "");            -- not a header,
      check (expanded_Macro ("d_wrap.c:18512:17: error: in expansion of macro 'zendlex'"),                                      "");            -- nor what is no such note.
      check (undeclared_Name ("foo_wrap.c:12: error: implicit declaration of function 'f'"),                                     "");     -- nor what does not give a line and a column,
      check (undeclared_Name ("foo_wrap.c:in:28: error: implicit declaration of function 'f'"),                                  "");
      check (undeclared_Name ("foo_wrap.c:12:28: warning: implicit declaration of function 'f'"),                                "");     -- nor what is not an error,
      check (undeclared_Name ("foo_wrap.c:2:5: error: expected expression before ';' token"),                                    "");     -- or of another kind,
      check (undeclared_Name ("foo_wrap.cxx:2:5: error: 'T' does not name a type"),                                              "");
      check (undeclared_Name ("foo_wrap.cxx:4:35: error: invalid use of 'c', which has no member named 'h'"),                    "");     -- nor one which does not begin with the name,
      check (undeclared_Name ("foo_wrap.c:(.text+0xc3): undefined reference to `f'"),                                            "");
      check (undeclared_Name ("foo_wrap.c:2:5: error: 'f'"),                                                                    "");
      check (undeclared_Name ("foo_wrap.c:2:5: error: "),                                                                        "");
      check (undeclared_Name (""),                                                                                               "");
   end Undeclared_Test;



   procedure Incomplete_Test
   --
   -- Of a class which the wrapper uses whole, though the headers but declare it, as g++ 16
   -- words it, and of the note of its declaration.
   --
   is
   begin
      check (incomplete_Type ("foo_wrap.cxx:4366:3: error: return type 'class mlir::StringAttr' is incomplete"),                        "mlir::StringAttr");
      check (incomplete_Type ("foo_wrap.cxx:4374:81: error: invalid use of incomplete type 'class mlir::StringAttr'"),                   "mlir::StringAttr");
      check (incomplete_Type ("foo_wrap.cxx:4439:20: error: aggregate 'mlir::AffineMap arg2' has incomplete type and cannot be defined"), "mlir::AffineMap");
      check (incomplete_Type ("foo_wrap.cxx:2:3: error: return type 'struct ::geo::Point' is incomplete"),                               "geo::Point");
      check (incomplete_Type ("foo_wrap.cxx:8143:146: error: return type 'class boost::shared_ptr<boost::exception_detail::error_info_base>' is incomplete"),
                                                                                                                                         "boost::shared_ptr");     -- Less the arguments of a template.
      check (incomplete_Type ("foo_wrap.cxx:2:3: error: aggregate 'const geo::Point p' has incomplete type and cannot be defined"),      "geo::Point");
      check (incomplete_Type ("/usr/include/c++/16/bits/unique_ptr.h:90:23: error: invalid application of 'sizeof' to incomplete type 'mlir::Region'"),
                                                                                                                                         "mlir::Region");
      check (incomplete_Type ("a.h:2:3: error: invalid application of 'sizeof' to incomplete type 'int []'"),                           "");
      check (incomplete_Type ("a.h:2:3: error: invalid application of 'sizeof' to a function type"),                                    "");
      check (incomplete_Type ("foo_wrap.cxx:2:3: error: variable 'H5::H5CPP_DLL H5::AbstractDs' has initializer but incomplete type"),   "");     -- Not of another kind,
      check (incomplete_Type ("crypto.h:49:33: error: field 'hash_ctx' has incomplete type"),                                            "");
      check (incomplete_Type ("foo_wrap.cxx:2:3: error: 'f' was not declared in this scope"),                                            "");
      check (incomplete_Type ("foo_wrap.cxx:2:3: error: aggregate 'int (*)(int) f' has incomplete type and cannot be defined"),         "");     -- nor of what is not a class,
      check (incomplete_Type ("foo_wrap.cxx:2:3: warning: return type 'class geo::Point' is incomplete"),                               "");     -- nor what is not an error.
      check (incomplete_Type (""),                                                                                                       "");

      check (declared_Class ("/x/Attributes.h:17:7: note: forward declaration of 'class mlir::StringAttr'"),                 "mlir::StringAttr");
      check (declared_Class ("/x/exception.hpp:17:50: note: declaration of 'class boost::shared_ptr<int>'"),                 "boost::shared_ptr");
      check (declared_Class ("/x/Attributes.h:17:7: error: forward declaration of 'class mlir::StringAttr'"),                "");     -- Not of what is not a note.
      check (declared_Class ("/x/a.h:1:2: note: in definition of macro 'M'"),                                                  "");

      check (standard_Header ("/x/p.hpp:216:5: note: 'std::map' is defined in header '<map>'; this is probably fixable by adding '#include <map>'"),
             "<map>");
      check (standard_Name   ("/x/p.hpp:216:5: note: 'std::map' is defined in header '<map>'; this is probably fixable by adding '#include <map>'"),
             "std::map");
      check (standard_Header ("/x/p.h:1:1: note: 'uint64_t' is defined in header '<stdint.h>'; did you forget to '#include <stdint.h>'?"),
             "<stdint.h>");
      check (standard_Header ("/x/p.hpp:216:5: error: 'std::map' is defined in header '<map>'"),   "");     -- Not of what is not a note,
      check (standard_Name   ("/x/p.hpp:216:5: error: 'std::map' is defined in header '<map>'"),   "");
      check (standard_Header ("/x/p.hpp:216:5: note: 'std::map' is defined in header ''"),          "");     -- nor without a header.
   end Incomplete_Test;



   procedure Handle_Test
   --
   -- Of a type which swig4ada took for a handle, which a check of the wrapper finds is none, as
   -- gcc and clang word it, since swig4ada 245f89a3.
   --
   is
      Ending : constant String := "is no handle of that size: show the tool the definition of the type.";
   begin
      check (handle_Type (  "foo_wrap.cxx:666:95: error: static assertion failed: swig4ada: 'u_int32_t' is read as an address in "
                          & "'db_c.a_a_db.pgsize', and " & Ending),
             "u_int32_t");
      check (handle_Type (  "foo_wrap.c:634:55: error: static assertion failed: ""swig4ada: \'u_int32_t\' is read as an address in "
                          & "\'db_c.a_a_db.pgsize\', and " & Ending & '"'),
             "u_int32_t");     -- As gcc writes it in a wrapper of C.
      check (handle_Type (  "foo_wrap.cxx:9:1: error: static assertion failed due to requirement 'swig_ada_asked_1': swig4ada: "
                          & "'GLfloat' is passed as an address by the pointer to a function 'gl_c.PFNGLCLEARPROC', and " & Ending),
             "GLfloat");     -- As clang words it, of a pointer to a function.
      check (handle_Type (  "foo_wrap.cxx:9:1: error: static assertion failed: swig4ada: 'struct geo::Hidden' is read as an "
                          & "address in 'geo_c.Holder.h', and " & Ending),
             "geo::Hidden");     -- Less its key.
      check (handle_Type ("foo_wrap.cxx:9:1: error: static assertion failed: the size of Point"),                         "");     -- Not another assertion,
      check (handle_Type ("foo_wrap.cxx:9:1: note: swig4ada: 'u_int32_t' is read as an address in 'p.q', and " & Ending), "");     -- nor what is not one.
      check (handle_Type (""),                                                                                            "");

      check (handle_Use (  "foo_wrap.cxx:666:95: error: static assertion failed: swig4ada: 'u_int32_t' is read as an address in "
                         & "'db_c.a_a_db.pgsize', and " & Ending),
             "db_c.a_a_db.pgsize");     -- What is read as an address,
      check (handle_Use (  "foo_wrap.c:634:55: error: static assertion failed: ""swig4ada: \'u_int32_t\' is read as an address in "
                         & "\'db_c.a_a_db.pgsize\', and " & Ending & '"'),
             "db_c.a_a_db.pgsize");
      check (handle_Use (  "foo_wrap.cxx:9:1: error: static assertion failed due to requirement 'swig_ada_asked_1': swig4ada: "
                         & "'GLfloat' is passed as an address by the pointer to a function 'gl_c.PFNGLCLEARPROC', and " & Ending),
             "");     -- not a pointer to a function which passes it,
      check (handle_Use ("foo_wrap.cxx:9:1: note: swig4ada: 'u_int32_t' is read as an address in 'p.q', and " & Ending),  "");     -- nor what is not a check.
   end Handle_Test;



   procedure Platform_Test
   --
   -- Those which gcc defines of the platform, not those of the compiler, the language or its
   -- options, which turn on syntax, nor a word which may be a name.
   --
   is
      Platform : constant swig4ada_GUI.Header.Definition_Map := platform_Macros;
   begin
      assert (Platform.contains ("__CHAR_BIT__") and then Platform ("__CHAR_BIT__") = "__CHAR_BIT__ 8",
              "'__CHAR_BIT__' should be defined as 8 ... failed !");

      for Each of swig4ada_GUI.Filenames.Vector' (["__BYTE_ORDER__", "__ORDER_LITTLE_ENDIAN__", "__ORDER_BIG_ENDIAN__", "__SIZEOF_POINTER__", "__INT_MAX__",
                                                    "__LONG_WIDTH__", "__DBL_MIN__"])
      loop
         assert (Platform.contains (Each),   Each & " should be of the platform ... failed !");
      end loop;

      assert ((for some Each of swig4ada_GUI.Filenames.Vector' (["__linux__", "__APPLE__", "__FreeBSD__", "_WIN32"]) => Platform.contains (Each)),
              "its system should be told ... failed !");
      assert ((for some Each of swig4ada_GUI.Filenames.Vector' (["__x86_64__", "__i386__", "__aarch64__", "__arm__", "__riscv"]) => Platform.contains (Each)),
              "its processor should be told ... failed !");

      for Each of swig4ada_GUI.Filenames.Vector' (["__GNUC__", "__GNUC_MINOR__", "__STDC__", "__STDC_VERSION__", "__VERSION__", "__OPTIMIZE__",
                                                    "__GCC_ATOMIC_INT_LOCK_FREE", "__SSE2__", "__FLT_EVAL_METHOD__", "linux", "unix"])
      loop
         assert (not Platform.contains (Each),   Each & " should not be of the platform ... failed !");
      end loop;

      declare
         Layout : constant swig4ada_GUI.Header.Definition_Map := layout_Macros;
      begin
         for Each of swig4ada_GUI.Filenames.Vector' (["__BYTE_ORDER__", "__ORDER_LITTLE_ENDIAN__", "__SIZEOF_LONG__", "__SIZEOF_POINTER__", "__INT_MAX__",
                                                       "__CHAR_BIT__"])
         loop
            assert (Layout.contains (Each),   Each & " should be of the layout ... failed !");
         end loop;

         assert (Layout.contains ("__LP64__") or else Layout.contains ("__ILP32__") or else Layout ("__SIZEOF_LONG__") = "__SIZEOF_LONG__ 4",
                 "the model of the data should be told ... failed !");

         for Each of swig4ada_GUI.Filenames.Vector' (["__SIZEOF_INT128__", "__SIZEOF_FLOAT128__", "__SIZEOF_FLOAT80__",     -- Not of types which swig4ada
                                                       "__DBL_MIN__", "__FLT_MAX__",                                       -- does not parse, nor of floating
                                                       "__linux__", "__x86_64__", "__aarch64__"])                          -- ones, nor the system or processor.
         loop
            assert (not Layout.contains (Each),   Each & " should not be of the layout ... failed !");
         end loop;
      end;
   end Platform_Test;



   procedure swig_Platform_Test
   --
   -- Those which swig4ada defines where it is given '-platform-macros', as its preprocessor
   -- tells what it makes of each name. A script stands in for swig4ada, which expands one name.
   --
   is
      use swig4ada_GUI.Header;

      Probes     : constant String := scratch_Folder & "/swig_platform";
      prior_Path : constant String := ada.environment_Variables.Value ("PATH");
      Told       : constant Definition_Map := platform_Definitions (  "@@ ""__SIZEOF_LONG__"" @ 8"                       & LF
                                                                   & "@@ ""__linux__"" @ 1  "                   & CR     & LF     -- Less blanks and a CR,
                                                                   & "@@ ""INT64_MIN"" @ (-9223372036854775807L-1)"      & LF
                                                                   & "@@ ""EMPTY"" @"                                    & LF     -- One of no body,
                                                                   & "@@ ""_WIN32"" @ _WIN32"                            & LF     -- not one which it leaves as it is,
                                                                   & "int @@ ""X"" @ 1"                                  & LF     -- nor what is not of a probe.
                                                                   & "@@ ""Y"" 1"                                        & LF
                                                                   & "@@ """" @ 1");


      procedure stand_in (Folder : in String;   Name : in String;   Status : in Natural := 0)
      --
      -- A script in the Folder which stands in for swig4ada, of which only the Name is defined, as
      -- 8, and which ends with the Status.
      --
      is
      begin
         save (Folder & "/swig4ada", "#!/bin/sh"                                       & LF
                                    & "for Each; do Probe=$Each; done"                  & LF     -- The last argument.
                                    & "sed 's/@ " & Name & "$/@ 8/' ""$Probe"""         & LF
                                    & "exit" & Status'Image                             & LF);
         GNAT.OS_Lib.set_Executable (Folder & "/swig4ada");
         ada.environment_Variables.set ("PATH", Folder & ":/usr/bin:/bin");
      end stand_in;

   begin
      assert (Natural (Told.Length) = 4,                                                  "four should be told ... failed !");
      check  (Told ("__SIZEOF_LONG__"), "__SIZEOF_LONG__ 8");
      check  (Told ("__linux__"),       "__linux__ 1");
      check  (Told ("INT64_MIN"),       "INT64_MIN (-9223372036854775807L-1)");
      check  (Told ("EMPTY"),           "EMPTY");

      stand_in (Probes & "/a", "__SIZEOF_LONG__");

      declare
         Macros : constant Definition_Map := swig_platform_Macros;
      begin
         assert (Natural (Macros.Length) = 1 and then Macros.contains ("__SIZEOF_LONG__"),   "that which swig4ada defines should be asked of it ... failed !");
         check  (Macros ("__SIZEOF_LONG__"), "__SIZEOF_LONG__ 8");
         assert (not ada.Directories.exists (check_Folder & "-platform"),          "the probe should be removed ... failed !");
      end;

      stand_in (Probes & "/b", "__CHAR_BIT__");     -- Another swig4ada is asked again.

      declare
         Macros : constant Definition_Map := swig_platform_Macros;
      begin
         assert (Natural (Macros.Length) = 1 and then Macros.contains ("__CHAR_BIT__"),      "another swig4ada should be asked again ... failed !");
      end;

      stand_in (Probes & "/c", "__CHAR_BIT__", Status => 1);
      assert (swig_platform_Macros.is_Empty,                                       "where swig4ada fails, there are none ... failed !");

      ada.environment_Variables.set ("PATH", Probes & "/none");
      assert (swig_platform_Macros.is_Empty,                                       "where there is no swig4ada, there are none ... failed !");

      ada.environment_Variables.set ("PATH", prior_Path);
   end swig_Platform_Test;



   procedure swig_Exceptions_Test
   --
   -- With '-cpp-exceptions', swig4ada, given '-compiler-macros' in C++, defines from the start
   -- the macros of more headers of the C++ library, as its wrapper then includes <stdexcept>
   -- and four more, so it is asked with it where the options have it. A script stands in for
   -- swig4ada, which defines __cpp_lib_string_view only with it.
   --
   is
      use swig4ada_GUI.Header;

      Probes     : constant String := scratch_Folder & "/swig_exceptions";
      prior_Path : constant String := ada.environment_Variables.Value ("PATH");
   begin
      ada.Directories.create_Path (Probes);
      save (Probes & "/swig4ada", "#!/bin/sh"                                                                                          & LF
                                & "for Each; do Probe=$Each; done"                                                                     & LF
                                & "case "" $* "" in *"" -cpp-exceptions ""*) Thrown='s/@ __cpp_lib_string_view$/@ 201803L/';; *) Thrown='s/^$//';; esac" & LF
                                & "sed -e 's/@ __GNUC__$/@ 16/' -e ""$Thrown"" ""$Probe"""                                             & LF);
      GNAT.OS_Lib.set_Executable (Probes & "/swig4ada");
      ada.environment_Variables.set ("PATH", Probes & ":/usr/bin:/bin");

      declare
         Plain  : constant Definition_Map := swig_compiler_Macros (is_CPP => True, Standard => "c++17");
         Thrown : constant Definition_Map := swig_compiler_Macros (is_CPP => True, Standard => "c++17", Exceptions => True);
         Ahead  : constant Known_Macros   := swig4ada_GUI.Module.option_Macros ("-c++ -compiler-macros -cpp-exceptions -std=c++17");
      begin
         assert (Plain.contains ("__GNUC__") and then not Plain.contains ("__cpp_lib_string_view"),   "without the option, none of those headers ... failed !");
         assert (Thrown.contains ("__cpp_lib_string_view"),                                            "with it, their macros ... failed !");
         check  (Thrown ("__cpp_lib_string_view"), "__cpp_lib_string_view 201803L");
         assert (Ahead.Predefined.contains ("__cpp_lib_string_view"),                                  "and the options should give it ... failed !");
         assert (not swig4ada_GUI.Module.option_Macros ("-c++ -compiler-macros -std=c++17").Predefined.contains ("__cpp_lib_string_view"),
                 "but not without it ... failed !");
         assert (not swig_compiler_Macros (is_CPP => False, Exceptions => True).contains ("__cpp_lib_string_view"),
                 "nor in C ... failed !");
      end;

      ada.environment_Variables.set ("PATH", prior_Path);
   end swig_Exceptions_Test;



   procedure swig_Library_Test
   --
   -- Those which swig4ada, given '-compiler-macros', defines at an '#include' of a header of the
   -- compiler's C++ library (since a8b67151), as its preprocessor tells them, of the standard,
   -- but none where a folder of '-I' has the header. A script stands in for swig4ada, for which
   -- only <chrono> is of the library, under C++20 and C++14 alone, and defines __cpp_lib_chrono,
   -- and of the library's own its guard, _GLIBCXX_CHRONO, as 1, that of the bits/chrono.h which
   -- it includes, which no header asked defines in its text, and so is not asked, and as nothing
   -- the _GLIBCXX_INCLUDE_NEXT_C_HEADERS which <cmath> defines in its text, as it asks all the
   -- usual headers at first. Under C++20 it defines the library's own too (since 47c0f533),
   -- __GLIBCXX__ and _GLIBCXX_RELEASE from the start, which are not asked at the header, and
   -- under C++14 it is older, and defines none from the start, so that none of them is asked.
   --
   is
      use swig4ada_GUI.Header;

      Probes     : constant String := scratch_Folder & "/swig_library";
      prior_Path : constant String := ada.environment_Variables.Value ("PATH");
      Names      :          Name_Set;
      Own        :          Name_Set;
   begin
      ada.Directories.create_Path (Probes & "/bin");
      ada.Directories.create_Path (Probes & "/own");
      save (Probes & "/own/chrono", "");
      save (Probes & "/bin/swig4ada", "#!/bin/sh"                                                                   & LF
                                    & "for Each; do Probe=$Each; done"                                              & LF
                                    & "case "" $* "" in"                                                            & LF
                                    & "   *"" -c++ -compiler-macros -std=c++20 -E ""*) Own='s/@ __GLIBCXX__$/@ 20260810/';;" & LF
                                    & "   *"" -c++ -compiler-macros -std=c++14 -E ""*) Own='s/^$//';;"              & LF
                                    & "   *) exit 1;;"                                                              & LF
                                    & "esac"                                                                        & LF
                                    & "sed -e ""$Own"" -e 's/@ _GLIBCXX_RELEASE$/@ 16/'"     -- From the start,
                                    & " -e 's/^@@ ""chrono"" @ swig4ada_GUI_library$/@@ ""chrono"" @ 1/'"     -- and at <chrono>.
                                    & " -e 's/^\(@@ ""chrono"" @@@.*\) __cpp_lib_chrono @@@/\1 201907L @@@/'"
                                    & " -e 's/^\(@@ ""chrono"" @@@.*\) _GLIBCXX_RELEASE @@@/\1 16 @@@/'"
                                    & " -e 's/^\(@@ ""chrono"" @@@.*\) _GLIBCXX_CHRONO @@@/\1 1 @@@/'"
                                    & " -e 's/^\(@@ ""chrono"" @@@.*\) _GLIBCXX_CHRONO_H @@@/\1 1 @@@/'"
                                    & " -e 's/^\(@@ ""chrono"" @@@.*\) _GLIBCXX_INCLUDE_NEXT_C_HEADERS @@@/\1 @@@/' ""$Probe""" & LF);
      GNAT.OS_Lib.set_Executable (Probes & "/bin/swig4ada");
      ada.environment_Variables.set ("PATH", Probes & "/bin:/usr/bin:/bin");

      Names.insert ("chrono");
      Names.insert ("foo.h");
      Own  .insert (Probes & "/own");

      declare
         Macros : constant Library_Map := library_Macros (Names, CPP_Version => 202002, Folders => Name_Sets.empty_Set);
      begin
         assert (Natural (Macros.Length) = 1 and then Macros.contains ("chrono"),          "only <chrono> should be of the library ... failed !");
         assert (Natural (Macros ("chrono").Length) = 3,                                   "with the three macros which swig4ada defines there ... failed !");
         assert (Macros ("chrono") ("__cpp_lib_chrono") = "__cpp_lib_chrono 201907L",      "of its value ... failed !");
         assert (Macros ("chrono") ("_GLIBCXX_CHRONO")  = "_GLIBCXX_CHRONO 1",             "and its guard ... failed !");
         assert (Macros ("chrono") ("_GLIBCXX_INCLUDE_NEXT_C_HEADERS") = "_GLIBCXX_INCLUDE_NEXT_C_HEADERS",
                 "and one which it defines as nothing ... failed !");
         assert (not Macros ("chrono").contains ("_GLIBCXX_CHRONO_H"),                    "but not one which no header asked defines in its text ... failed !");
         assert (not ada.Directories.exists (check_Folder & "-library"),                   "the probe should be removed ... failed !");
      end;

      declare
         Macros : constant Library_Map := library_Macros (Names, CPP_Version => 201402, Folders => Name_Sets.empty_Set);
      begin
         assert (Macros.contains ("chrono") and then Macros ("chrono").is_Empty,          "none of its own, of an older swig4ada ... failed !");
      end;

      declare
         Macros : constant Library_Map := library_Macros (Names, CPP_Version => 202002, Folders => Own);
      begin
         assert (Macros.contains ("chrono") and then Macros ("chrono").is_Empty,          "none where a folder of -I has it ... failed !");
      end;

      assert (library_Macros (Names, CPP_Version => 201703, Folders => Name_Sets.empty_Set).is_Empty,   "nor where swig4ada fails ... failed !");

      ada.environment_Variables.set ("PATH", Probes & "/none");
      assert (library_Macros (Names, CPP_Version => 202302, Folders => Name_Sets.empty_Set).is_Empty,   "nor where there is no swig4ada ... failed !");

      ada.environment_Variables.set ("PATH", prior_Path);
   end swig_Library_Test;



   procedure swig_Queries_Test
   --
   -- What swig4ada answers of the questions by which a header asks the compiler what it has
   -- (since 54040ba4), as its preprocessor tells them, of the language and the standard, each
   -- asked once. A script stands in for swig4ada, which has gcc's preprocessor answer them, as
   -- swig4ada's table was made of gcc's answers, under C++20 alone, and notes each run.
   --
   is
      use swig4ada_GUI.Header;

      Probes     : constant String := scratch_Folder & "/swig_queries";
      prior_Path : constant String := ada.environment_Variables.Value ("PATH");
      Questions  :          Name_Set;


      function Runs return Natural     -- Of the stand-in, so far.
      is (if ada.Directories.exists (Probes & "/runs") then Natural (ada.Directories.Size (Probes & "/runs")) else 0);

   begin
      ada.Directories.create_Path (Probes & "/bin");
      save (Probes & "/bin/swig4ada", "#!/bin/sh"                                                                   & LF
                                    & "for Each; do Probe=$Each; done"                                              & LF
                                    & "printf x >> " & Probes & "/runs"                                             & LF
                                    & "case "" $* "" in *"" -c++ -compiler-macros -std=c++20 -E ""*) ;; *) exit 1;; esac" & LF
                                    & "exec gcc -E -P -x c++ -std=gnu++20 ""$Probe"""                               & LF);
      GNAT.OS_Lib.set_Executable (Probes & "/bin/swig4ada");
      ada.environment_Variables.set ("PATH", Probes & "/bin:/usr/bin:/bin");

      Questions.insert ("defined (__has_include)");
      Questions.insert ("__has_cpp_attribute (nodiscard)");
      Questions.insert ("__has_builtin (__builtin_expect)");
      Questions.insert ("__has_cpp_attribute (no_such_attribute)");

      declare
         Answers : constant Answer_Map := query_Answers (Questions, is_CPP => True, Version => 202002);
      begin
         assert (Natural (Answers.Length) = 4,                                        "each question should be answered ... failed !");
         assert (Answers ("defined (__has_include)") = 1,                             "of whether swig4ada knows the operators ... failed !");
         assert (Answers ("__has_cpp_attribute (nodiscard)") = 201907,                "with the value of each digit ... failed !");
         assert (Answers ("__has_builtin (__builtin_expect)") = 1,                    "of a builtin ... failed !");
         assert (Answers ("__has_cpp_attribute (no_such_attribute)") = 0,             "and of none ... failed !");
         assert (not ada.Directories.exists (check_Folder & "-queries"),              "the probe should be removed ... failed !");
         assert (Runs = 1,                                                            "of one run ... failed !");
      end;

      assert (Natural (query_Answers (Questions, is_CPP => True, Version => 202002).Length) = 4 and then Runs = 1,   "a question should be asked once ... failed !");
      assert (query_Answers (Questions, is_CPP => True, Version => 201703).is_Empty,                     "none where swig4ada fails ... failed !");

      ada.environment_Variables.set ("PATH", Probes & "/none");
      assert (query_Answers (Questions, is_CPP => False, Version => 0).is_Empty,                         "nor where there is no swig4ada ... failed !");

      ada.environment_Variables.set ("PATH", prior_Path);
   end swig_Queries_Test;



   procedure Unknown_Test
   --
   -- The names which gcc tells that it does not know in headers, and of those which a header
   -- of the C library declares, that header.
   --
   is
      Folder   : constant String := scratch_Folder & "/unknown";
      Stops    : swig4ada_GUI.Header.Name_Set;
      Standard : swig4ada_GUI.Header.Definition_Map;


      function Image (Names : in swig4ada_GUI.Header.Name_Set) return String     -- Each after a blank.
      is
         Result : unbounded_String;
      begin
         for Each of Names
         loop
            append (Result, Each & " ");
         end loop;

         return to_String (Result);
      end Image;

   begin
      save (Folder & "/use.h",   "uint64_t big (FILE *f, Own o);" & LF & "int n [N];" & LF & "static int none (void *p) { return p == NULL; }");
      save (Folder & "/stop.h",  "#include <no_such_header.h>" & LF & "Own after (void);");

      declare
         Unknown : constant swig4ada_GUI.Header.Name_Set := unknown_Names ([Folder & "/use.h"], Options => "", Stops => Stops, Standard => Standard);
      begin
         check (Image (Unknown),   "FILE N Own uint64_t ");     -- Of types, and of a value in a declaration.
         assert (Stops.is_Empty,   "there should be no stop ... failed !");

         assert (Standard.contains ("uint64_t") and then Standard ("uint64_t") = "stdint.h",   "uint64_t should be of <stdint.h> ... failed !");
         assert (Standard.contains ("FILE")     and then Standard ("FILE")     = "stdio.h",    "FILE should be of <stdio.h> ... failed !");
         assert (not Standard.contains ("Own"),                                                 "Own should be of none ... failed !");
         assert (Standard.contains ("NULL")     and then Standard ("NULL")     = "stddef.h",   "NULL, in the body of a function, should be of <stddef.h> ... failed !");
      end;

      declare
         Unknown : constant swig4ada_GUI.Header.Name_Set := unknown_Names ([Folder & "/stop.h"], Options => "", Stops => Stops, Standard => Standard);
      begin
         assert (Unknown.is_Empty,   "nothing should be told of after a fatal error ... failed !");
         check (Image (Stops),       "no_such_header.h: No such file or directory ");
         assert (Standard.is_Empty,  "nor any header of the C library ... failed !");
      end;

      save (Folder & "/ahead.h",   "BEGIN_DECLS" & LF & ASCII.HT & "API_EXPORT  void f (void);" & LF & "int x y;"     -- As XawInit.h, fann_cascade.h,
                                 & LF & "DECLARE (T);");                                                             -- and z3_api.h.

      declare
         Unknown : constant swig4ada_GUI.Header.Name_Set := unknown_Names ([Folder & "/ahead.h"], Options => "", Stops => Stops, Standard => Standard);
      begin
         check (Image (Unknown),   "API_EXPORT BEGIN_DECLS DECLARE ");     -- Of a name alone ahead of what gcc expects a ';' before, after a tab too,
      end;                                                                  -- but not 'x' of 'int x y;', and of one which gcc gives the type 'int'.

      save (Folder & "/head.h",   "MOD_BEGIN (x)" & LF & ASCII.HT & "int a;" & LF & "MOD_END (x)" & LF & "int f (void);");     -- As php_libxml.h's

      declare                                                                                                                    -- ZEND_BEGIN_MODULE_GLOBALS,
         Unknown : constant swig4ada_GUI.Header.Name_Set := unknown_Names ([Folder & "/head.h"], Options => "", Stops => Stops, Standard => Standard);
      begin
         check (Image (Unknown),   "MOD_BEGIN ");     -- which gcc reads as the definition of a function in the style of K&R, and tells no name of.
      end;

      save (Folder & "/name.h",   "#define SUFFIX(a, b) GLOBAL (a, b)" & LF                -- As cblas_f77.h's F77_GLOBAL, of cblas_mangling.h,
                                & "void SUFFIX (sdot, SDOT) (const int *n);");             -- by its own macro.

      declare
         Unknown : constant swig4ada_GUI.Header.Name_Set := unknown_Names ([Folder & "/name.h"], Options => "", Stops => Stops, Standard => Standard);
      begin
         check (Image (Unknown),   "GLOBAL ");     -- Where the name of a function is, which gcc reads as a function which returns one.
      end;

      save (Folder & "/tag.h",   "struct known;" & LF                                                -- As avtp_aaf.h's avtp_stream_pdu, of avtp.h.
                               & "int get (const struct pdu *p, struct known *k, union u *v);" & LF
                               & "int set (enum e *e);");

      declare
         Unknown : constant swig4ada_GUI.Header.Name_Set := unknown_Names ([Folder & "/tag.h"], Options => "", Stops => Stops, Standard => Standard);
      begin
         check (Image (Unknown),   "e pdu u ");     -- A structure, a union or an enumeration which a parameter declares, which no
      end;                                          -- header has declared, but not one declared ahead.
   end Unknown_Test;



   procedure Limits_Test
   --
   -- The names of the limits of C, and the macros which the headers of the system define.
   --
   is
      Limits : constant swig4ada_GUI.Header.Name_Set := limit_Names;
      Folder : constant String                       := scratch_Folder & "/system";
   begin
      for Each of swig4ada_GUI.Filenames.Vector' (["UINT32_MAX", "UINTPTR_MAX", "INT64_MIN", "SIZE_MAX", "WCHAR_MAX",     -- Of <stdint.h>,
                                                    "CHAR_BIT",   "CHAR_MAX",    "LLONG_MIN", "MB_LEN_MAX",                -- of <limits.h>,
                                                    "UINT32_C",   "INTMAX_C",                                               -- and of their constants,
                                                    "FLT_RADIX",  "DBL_MANT_DIG", "FLT_MIN_EXP",                            -- and those of <float.h> which are whole numbers,
                                                    "PATH_MAX",   "NAME_MAX",     "SSIZE_MAX",                              -- and those of POSIX,
                                                    "_POSIX_THREADS", "_POSIX_TIMERS", "_POSIX_VERSION"])                   -- and its options, of <unistd.h>,
      loop
         assert (Limits.contains (Each),   Each & " should be a limit ... failed !");
      end loop;

      for Each of swig4ada_GUI.Filenames.Vector' (["LONG_LONG_MAX",                                            -- Not GNU's,
                                                    "__INT64_C", "__INT_MAX__", "_STDINT_H", "__GLIBC__",      -- nor those of the library and gcc,
                                                    "FLT_MAX", "DBL_EPSILON", "__FLT_RADIX__",                 -- nor the values of a floating type,
                                                    "_POSIX_C_SOURCE", "_UNISTD_H"])                           -- nor the features of POSIX.
      loop
         assert (not Limits.contains (Each),   Each & " should not be a limit ... failed !");
      end loop;

      declare
         Defined : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["stdint.h"], is_CPP => False, Options => "");
      begin
         assert (Defined.contains ("UINT32_MAX"),   "<stdint.h> should define UINT32_MAX ... failed !");
         assert (Defined.contains ("UINT32_C") and then ada.Strings.fixed.Head (Defined ("UINT32_C"), 12) = "UINT32_C(c) ",     -- By its name, with its parameters.
                 "UINT32_C should be given with its parameters ... failed !");
         assert (Defined.contains ("__INT_MAX__"),   "gcc's own should be given too ... failed !");
      end;

      assert (not included_Macros (["stdio.h"],               is_CPP => False, Options => "").contains ("UINTPTR_MAX"),   "<stdio.h> should not define UINTPTR_MAX ... failed !");
      assert (    included_Macros (["no/such.h", "stdint.h"], is_CPP => False, Options => "").contains ("UINT32_MAX"),    "a header which is not found should be passed over ... failed !");
      assert (    included_Macros (["cstdint"],               is_CPP => True,  Options => "").contains ("UINT32_MAX"),    "<cstdint> should define it in C++ ... failed !");
      assert (not included_Macros (["cstdint"],               is_CPP => False, Options => "").contains ("UINT32_MAX"),    "<cstdint> should not be found in C ... failed !");
      assert (    included_Macros (swig4ada_GUI.Filenames.Vectors.empty_Vector, is_CPP => False, Options => "").is_Empty,   "none should be asked for nothing ... failed !");

      save (Folder & "/own.h",     "#define OWN_LIMIT 7");
      save (Folder & "/wrong.h",   "#error ""wrong""" & LF & "#define AFTER_ERROR 1");

      declare
         Defined : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["own.h", "wrong.h"], is_CPP => False,
                                                                                    Options => "-c++ -I" & Folder & " -DGIVEN=2 -std=c++17 -outdir out");
      begin
         assert (Defined.contains ("OWN_LIMIT"),     "one of a '-I' folder should be found ... failed !");      -- With the '-I' and '-D' of the options alone,
         assert (Defined.contains ("GIVEN"),         "a '-D' of the options should be defined ... failed !");
         assert (Defined.contains ("AFTER_ERROR"),   "they should be given though gcc tells of an '#error' ... failed !");
      end;

      save (Folder & "/which.h",   "#ifdef __GNUC__"                                                    & LF
                                 & "#define WHICH gnu"                                                  & LF
                                 & "#else"                                                              & LF
                                 & "#define WHICH other"                                                & LF
                                 & "#endif"                                                             & LF
                                 & "#if defined (__has_attribute) && __has_attribute (__cleanup__)"    & LF
                                 & "#define AUTO(T) T __attribute__ ((cleanup (f)))"                   & LF
                                 & "#else"                                                              & LF
                                 & "#define AUTO(T) T"                                                  & LF
                                 & "#endif"                                                             & LF
                                 & "#if defined (__has_attribute) && !__has_attribute (__packed__)"    & LF
                                 & "#define NO_ATTRIBUTE"                                               & LF
                                 & "#endif"                                                             & LF
                                 & "#if defined (__has_builtin) && !__has_builtin (__builtin_expect)"  & LF
                                 & "#define NO_BUILTIN"                                                 & LF
                                 & "#endif");
      declare
         GNU    : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["which.h"], is_CPP => False, Options => "-I" & Folder);
         Other  : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["which.h"], is_CPP => False, Options => "-I" & Folder, as_GNU => False);
         in_CPP : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["string", "which.h"], is_CPP => True,  Options => "-I" & Folder, as_GNU => False);
      begin
         assert (GNU   ("WHICH") = "WHICH gnu",                                 "gcc should be GNU C ... failed !");
         assert (GNU   ("AUTO")  = "AUTO(T) T __attribute__ ((cleanup (f)))",  "and have the attribute ... failed !");
         assert (Other ("WHICH") = "WHICH other",                               "else it should not ... failed !");     -- As a compiler which is not GNU C,
         assert (Other ("AUTO")  = "AUTO(T) T",                                 "nor have it ... failed !");             -- which has no attribute,
         assert (not Other.contains ("__GNUC__"),                               "__GNUC__ should not be defined ... failed !");
         assert (in_CPP ("WHICH") = "WHICH other",                              "in C++ too ... failed !");
         assert (in_CPP.contains ("_GLIBCXX_STRING"),                           "where the C++ library reads on ... failed !");     -- though it tests them,
         assert (Other.contains ("NO_ATTRIBUTE") and Other.contains ("NO_BUILTIN"),   "as each is told as 0, not undefined ... failed !");     -- as they are 0.
         assert (not (GNU.contains ("NO_ATTRIBUTE") or GNU.contains ("NO_BUILTIN")),    "where gcc has them ... failed !");
      end;

      -- The undefinitions of a file which one of the Undoing names are passed over, as a draft
      -- does not follow it, and each header of the library which gcc reads includes it after its
      -- declarations, as upb's do its port/undef.inc.
      --
      save (Folder & "/up/port/def.inc",     "#define UP_INLINE static inline" & LF & "#define UP_GONE 1");
      save (Folder & "/up/port/undef.inc",   "#undef UP_INLINE" & LF & "#undef UP_GONE");
      save (Folder & "/up/arena.h",          "#include ""up/port/def.inc""" & LF & "UP_INLINE int f (void);" & LF & "#include ""up/port/undef.inc""" & LF
                                           & "#define UP_TEMPORARY 1"     & LF & "#undef UP_TEMPORARY");
      declare
         Options : constant String := "-I" & Folder;
         Plain   : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["up/port/def.inc", "up/arena.h"], is_CPP => False, Options => Options);
         Passed  : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["up/port/def.inc", "up/arena.h"], is_CPP => False, Options => Options,
                                                                                    Undoing => ["up/port/undef.inc"]);
         Other   : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["up/port/def.inc", "up/arena.h"], is_CPP => False, Options => Options,
                                                                                    Undoing => ["port/other.inc"]);
      begin
         assert (not Plain.contains ("UP_INLINE"),                    "a later header undefines it ... failed !");
         assert (Passed.contains ("UP_INLINE") and then Passed ("UP_INLINE") = "UP_INLINE static inline",
                 "but not where its file is undoing ... failed !");
         assert (Passed.contains ("UP_GONE"),                         "each of its undefinitions should be passed over ... failed !");
         assert (not Passed.contains ("UP_TEMPORARY"),                "but not those of another file ... failed !");
         assert (        Natural (Passed.Length) = Natural (Plain.Length) + 2     -- As gcc tells them at the end ('-dM'), its own too ('__INT_MAX__').
                 and then (for all Each in Plain.iterate =>          Passed.contains (swig4ada_GUI.Header.Definition_Maps.Key (Each))
                                                           and then Passed (swig4ada_GUI.Header.Definition_Maps.Key (Each))
                                                                    = swig4ada_GUI.Header.Definition_Maps.Element (Each)),
                 "and the rest should be told as before ... failed !");
         assert (not Other.contains ("UP_INLINE"),                    "nor where another is named ... failed !");
      end;

      declare
         Above   : constant String := ada.Directories.containing_Directory (check_Folder) & "/s4g_above.inc";
         Defined : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["up/port/def.inc", "up/arena.h"], is_CPP => False, Options => "-I" & Folder,
                                                                                    Undoing => ["../s4g_above.inc", "/s4g_absolute.inc", "up/port/undef.inc"]);
      begin
         assert (Defined.contains ("UP_INLINE"),                                  "one name should be emptied with others which can not be ... failed !");
         assert (not ada.Directories.exists (Above),                              "a name which goes up a folder should not be written ... failed !");
         assert (not ada.Directories.exists (check_Folder & "-emptied"),          "the empty files should be removed after ... failed !");
      end;

      declare
         Loud : unbounded_String;     -- A header of which gcc tells more than a pipe holds, as of protobuf's port_def.inc read again.
      begin
         for Each in 1 .. 1_000
         loop
            declare
               Name : constant String := "LOUD_" & ada.Strings.fixed.trim (Each'Image, ada.Strings.Left);
            begin
               append (Loud,   "#error ""this header tells of much""" & LF
                             & "#define " & Name & " 1"                & LF
                             & "#define " & Name & " 2"                & LF);     -- Which gcc tells is redefined.
            end;
         end loop;

         save (Folder & "/loud.h",   to_String (Loud) & "#define AFTER_LOUD 1");
         assert (included_Macros (["loud.h"], is_CPP => False, Options => "-I" & Folder).contains ("AFTER_LOUD"),
                 "gcc should be read to its end, though it tells much ... failed !");
      end;

      -- Where gcc stops, at an include which it does not find, and which is not read as an empty
      -- file, as it goes up a folder, those which it has defined by then are told, as it defined
      -- them last, but none after.
      --
      declare
         function Name (Each : in Positive) return String
         is ("STOP_" & ada.Strings.fixed.trim (Each'Image, ada.Strings.Left));

         function Value (Each : in Positive) return String
         is (Name (Each) & " " & Name (Each) & "_which_is_long_enough_to_fill_a_block");

         Stopping : unbounded_String;     -- Which gcc tells of errors amid, as it writes the definitions, which must not come within one.
      begin
         for Each in 1 .. 1_000
         loop
            append (Stopping,   "#error ""this header tells of much""" & LF
                              & "#define " & Value (Each)               & LF);
         end loop;

         save (Folder & "/stops.h",   "#define UNDONE 1" & LF & "#undef UNDONE" & LF & "#define REDONE 1" & LF & "#undef REDONE" & LF & "#define REDONE 2" & LF
                                    & to_String (Stopping)
                                    & "#include ""../s4g_no_such_header.h""" & LF
                                    & "#define PAST_STOP 1");
         declare
            Told : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["stops.h"], is_CPP => False, Options => "-I" & Folder);
         begin
            assert (Told.contains ("STOP_1"),                                     "those ahead of where gcc stops should be told ... failed !");
            assert ((for all Each in 1 .. 1_000 =>          Told.contains (Name (Each))
                                                   and then Told (Name (Each)) = Value (Each)),
                    "each whole, though gcc tells of errors meanwhile ... failed !");
            assert (not Told.contains ("UNDONE"),                                 "an undefinition should be heeded ... failed !");
            assert (Told.contains ("REDONE") and then Told ("REDONE") = "REDONE 2",   "as should the last definition ... failed !");
            assert (not Told.contains ("PAST_STOP"),                              "but none after ... failed !");
            assert (Told.contains ("__INT_MAX__"),                                "and gcc's own too ... failed !");
         end;
      end;

      -- A header which one of them includes and gcc does not find is read as an empty file, as is
      -- each after it, of a folder too, those after the second all at once, as gcc tells them all
      -- where it takes them for files to be made ('-M -MG'), but not one which is absolute.
      --
      save (Folder & "/gaps.h",   "#define BEFORE_GAP 1"           & LF
                                & "#include <s4g_gap_one.h>"       & LF
                                & "#define BETWEEN_GAPS 1"         & LF
                                & "#include ""sub/s4g_gap_two.h""" & LF
                                & "#define AFTER_GAPS 1");
      declare
         had_Language : constant Boolean := ada.environment_Variables.exists ("LANGUAGE");
         old_Language : constant String  := ada.environment_Variables.Value  ("LANGUAGE", Default => "");

         function told_in_German return swig4ada_GUI.Header.Definition_Map
         --
         -- As gcc then tells that it does not find a header in German ("Datei oder Verzeichnis
         -- nicht gefunden"), where the locale is not 'C', unless it is given 'LC_ALL=C'.
         --
         is
         begin
            ada.environment_Variables.set ("LANGUAGE", "de");

            return Result : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["gaps.h"], is_CPP => False, Options => "-I" & Folder)
            do
               if had_Language
               then
                  ada.environment_Variables.set   ("LANGUAGE", old_Language);
               else
                  ada.environment_Variables.clear ("LANGUAGE");
               end if;
            end return;
         end told_in_German;

         Told : constant swig4ada_GUI.Header.Definition_Map := told_in_German;
      begin
         assert (Told.contains ("BEFORE_GAP"),                                    "those ahead of a header which gcc does not find should be told ... failed !");
         assert (Told.contains ("BETWEEN_GAPS") and Told.contains ("AFTER_GAPS"),   "and those after it, as it is read as an empty file ... failed !");
         assert (not ada.Directories.exists (check_Folder & "-emptied"),          "which should be removed after ... failed !");
      end;

      declare
         function Image (Each : in Positive) return String
         is (ada.Strings.fixed.trim (Each'Image, ada.Strings.Left));

         Gaps : unbounded_String;
      begin
         for Each in 1 .. 11
         loop
            append (Gaps,   "#define GAP_" & Image (Each) & " 1"    & LF
                          & "#include <s4g_gaps/" & Image (Each) & ".h>" & LF);
         end loop;

         save (Folder & "/many_gaps.h",   to_String (Gaps) & "#define PAST_GAPS 1");

         declare
            Told : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["many_gaps.h"], is_CPP => False, Options => "-I" & Folder);
         begin
            assert (Told.contains ("GAP_10") and Told.contains ("GAP_11"),        "those ahead of the 11th should be told ... failed !");
            assert (Told.contains ("PAST_GAPS"),                                  "and those after it, as all are made at once ... failed !");
         end;
      end;

      save (Folder & "/absolute_gap.h",   "#define BEFORE_ABSOLUTE 1" & LF & "#include ""/s4g_absolute_gap.h""" & LF & "#define AFTER_ABSOLUTE 1");
      declare
         Told : constant swig4ada_GUI.Header.Definition_Map := included_Macros (["absolute_gap.h"], is_CPP => False, Options => "-I" & Folder);
      begin
         assert (Told.contains ("BEFORE_ABSOLUTE"),                               "those ahead of an absolute header should be told ... failed !");
         assert (not Told.contains ("AFTER_ABSOLUTE"),                            "but none after it, as it is not made ... failed !");
         assert (not ada.Directories.exists ("/s4g_absolute_gap.h"),              "nor written ... failed !");
      end;
   end Limits_Test;



   procedure search_Folders_Test
   --
   -- Those in which gcc looks for a header of the system, as absolute names.
   --
   is
      function has_Header (Folders : in swig4ada_GUI.Filenames.Vector;   Name : in String) return Boolean
      is (for some Each of Folders => swig4ada_GUI.Filenames.is_Readable (Each & "/" & Name));

   begin
      assert (search_Folders (is_CPP => False).contains ("/usr/include"),           "C should look in /usr/include ... failed !");
      assert (has_Header (search_Folders (is_CPP => False), "stdint.h"),           "C should find stdint.h ... failed !");
      assert (not has_Header (search_Folders (is_CPP => False), "cstdint"),        "C should not find cstdint ... failed !");
      assert (has_Header (search_Folders (is_CPP => True),  "cstdint"),            "C++ should find cstdint ... failed !");
      assert (search_Folders (is_CPP => True).contains ("/usr/include"),            "C++ should look in /usr/include ... failed !");

      for Each of search_Folders (is_CPP => True)
      loop
         assert (Each (Each'First) = '/' and then ada.Strings.fixed.Index (Each, "/..") = 0,   "'" & Each & "' should be absolute ... failed !");
      end loop;
   end search_Folders_Test;



   procedure library_File_Test
   --
   -- The shared library which the linker takes for '-l' and a name: in the folders which it is
   -- given, else in those of gcc, which LIBRARY_PATH adds to.
   --
   is
      had_Path : constant Boolean := ada.environment_Variables.exists ("LIBRARY_PATH");
      old_Path : constant String  := (if had_Path then ada.environment_Variables.Value ("LIBRARY_PATH") else "");


      procedure restore
      is
      begin
         if had_Path
         then   ada.environment_Variables.set   ("LIBRARY_PATH", old_Path);
         else   ada.environment_Variables.clear ("LIBRARY_PATH");
         end if;
      end restore;

   begin
      save (scratch_Folder & "/lib1/libs4gone.so",   "");
      save (scratch_Folder & "/lib1/libs4gtwo.so",   "");
      save (scratch_Folder & "/lib2/libs4gtwo.so",   "");

      ada.environment_Variables.set ("LIBRARY_PATH", scratch_Folder & "/lib2");

      check (library_File ("s4gone",  Folders => [scratch_Folder & "/lib1"]),   scratch_Folder & "/lib1/libs4gone.so");
      check (library_File ("s4gtwo",  Folders => [scratch_Folder & "/lib1"]),   scratch_Folder & "/lib1/libs4gtwo.so");     -- Those given first,
      check (library_File ("s4gtwo",  Folders => []),                          scratch_Folder & "/lib2/libs4gtwo.so");     -- then gcc's.
      check (library_File ("s4gone",  Folders => []),                          "");
      check (library_File ("s4gnone", Folders => [scratch_Folder & "/lib1"]),   "");

      assert (library_File ("c", Folders => []) /= "",   "the C library should be found ... failed !");

      restore;

      check (library_File ("s4gtwo",  Folders => []),                          "");     -- They are asked again where the path changes.

   exception
      when others =>
         restore;
         raise;
   end library_File_Test;



   procedure finish (the_Generator : in out swig4ada_GUI.Generator.Item;   Output : in out unbounded_String)
   is
      Part : unbounded_String;
   begin
      for Each in 1 .. 6_000     -- A minute.
      loop
         the_Generator.gather (Part);
         append (Output, Part);

         if not the_Generator.is_Running
         then
            return;
         end if;

         delay 0.01;
      end loop;

      the_Generator.stop;
      fail ("the compiler should have ended ... failed !");
   end finish;



   procedure compile_Test
   --
   -- Compiles a binding which is written by hand, as the real compilers are needed to show
   -- that the commands are right.
   --
   is
      use ada.Calendar;

      Folder  : constant String := scratch_Folder & "/lib";
      Support : constant String := scratch_Folder & "/support";
      Check   : constant String := scratch_Folder & "/check";
      Since   : constant Time   := Clock;


      procedure compile (Errors : out unbounded_String;   Failed : out Boolean;   Libraries : in String := "-lm")
      --
      -- As the window does, it leaves out the link when the wrapper does not compile.
      --
      is
         the_Plan      : constant Plan := to_Plan (Filename  => Folder & "/foo.i",
                                                   Options   => "-I" & Folder & "/include",
                                                   Messages  => "Creating package 'foo_c'"              & LF
                                                              & "Creating package 'foo_c.Binding'"      & LF
                                                              & "Creating package body 'foo_c.Binding'" & LF     -- Of '-thicken', where it is there.
                                                              & "Creating package 'foo_c.User'"         & LF,
                                                   Since     => Since,
                                                   Support   => Support,
                                                   Libraries => Libraries);
         the_Generator  : swig4ada_GUI.Generator.Item;
         Output         : unbounded_String;
         wrapper_Failed : Boolean := False;
      begin
         Failed := False;

         if ada.Directories.exists (Check)     -- As the window makes it afresh.
         then
            ada.Directories.delete_Tree (Check);
         end if;

         save (Check & "/check.gpr", project_Text (the_Plan));
         for Each in 1 .. check_Count (the_Plan)
         loop
            save (Check & "/" & check_File (Each), check_Text (the_Plan, Each));
         end loop;
         save (Check & "/imports.c", imports_Text (the_Plan));

         for Each in Step
         loop
            declare
               the_Command : constant String := Command (the_Plan, Each, Project => Check & "/check.gpr");
            begin
               if         the_Command /= ""
                 and then not (Each = link_Wrapper and wrapper_Failed)
               then
                  the_Generator.run (the_Command, in_Folder => Check);
                  finish (the_Generator, Output);

                  Failed         := Failed or the_Generator.exit_Status /= 0;
                  wrapper_Failed := Each = compile_Wrapper and the_Generator.exit_Status /= 0;
               end if;
            end;
         end loop;

         Errors := to_unbounded_String (Errors_in (to_String (Output), Folder));
      end compile;


      Errors : unbounded_String;
      Failed : Boolean;
   begin
      save (Folder  & "/foo.i",            "%module foo_c");
      save (Folder  & "/include/foo.h",    "int total (int a, int b);" & LF & "int twice (int a);" & LF);
      save (Folder  & "/foo_wrap.c",       "#include ""foo.h""" & LF & "int broken = ;" & LF);
      save (Support & "/swig.ads",         "package swig is"                  & LF & "end swig;"            & LF);
      save (Folder  & "/foo_c.ads",        "with swig;"                       & LF & "package foo_c is"     & LF & "end foo_c;" & LF);
      save (Folder  & "/foo_c-binding.ads", "package foo_c.Binding is"        & LF & "   X : Integer := ""a"";" & LF & "end foo_c.Binding;" & LF);
      save (Folder  & "/foo_c-user.ads",   "with foo_c.Binding;"              & LF & "package foo_c.User is" & LF & "end foo_c.User;" & LF);

      compile (Errors, Failed);

      assert (Failed,   "the binding should not compile ... failed !");
      assert (Index (Errors, "foo_wrap.c:2:") = 1,   "the error of the wrapper is not first in '" & to_String (Errors) & "' ... failed !");
      assert (count (Errors, "foo_c-binding.ads:2:") = 2,
              "the two lines of the error of the spec should be told once in '" & to_String (Errors) & "' ... failed !");
      assert (error_Count (to_String (Errors)) = 3,   "there should be three errors in '" & to_String (Errors) & "' ... failed !");
      assert (Index (Errors, "wrapper.o") = 0,        "the wrapper which did not compile should not be linked ... failed !");

      -- A spec which withs a unit which is not found is told of at its own line, not at that of
      -- the check unit, which withs the spec.
      --
      save (Folder & "/foo_c-user.ads",   "with foo_c.Missing;"              & LF & "package foo_c.User is" & LF & "end foo_c.User;" & LF);

      compile (Errors, Failed);

      assert (Failed,   "the binding with a missing unit should not compile ... failed !");
      assert (Index (Errors, "foo_c-user.ads:1:") > 0,   "the missing unit should be told at the spec in '" & to_String (Errors) & "' ... failed !");
      assert (Index (Errors, check_Unit) = 0,            "the check unit should not be told of in '" & to_String (Errors) & "' ... failed !");
      assert (count (Errors, "foo_c-binding.ads:2:") = 2,
              "the error of the other spec should be told once in '" & to_String (Errors) & "' ... failed !");

      save (Folder & "/foo_c-user.ads",   "with foo_c.Binding;"              & LF & "package foo_c.User is" & LF & "end foo_c.User;" & LF);

      -- The library which is given, that of mathematics, has neither function which the
      -- wrapper calls, nor the variable which a spec imports.
      --
      save (Folder & "/foo_wrap.c",         "#include ""foo.h""" & LF
                                          & "int Ada_total (int a, int b) { return total (a, b); }" & LF
                                          & "int Ada_twice (int a)        { return twice (a); }"    & LF);
      save (Folder & "/foo_c-binding.ads",  "package foo_c.Binding is"                                         & LF
                                          & "   function total (a, b : Integer) return Integer;"               & LF
                                          & "   pragma Import (C, total, ""Ada_total"");"                      & LF     -- Of the wrapper.
                                          & "   lost_count : Integer;"                                         & LF
                                          & "   pragma Import (C, lost_count, ""lost_count"");"                & LF     -- Of the library.
                                          & "end foo_c.Binding;"                                               & LF);

      compile (Errors, Failed);

      assert (Failed,                                    "the binding should not link ... failed !");
      assert (missing_Count (to_String (Errors)) = 3,    "three symbols should be missing in '" & to_String (Errors) & "' ... failed !");
      assert (count (Errors, "reference to `lost_count'") = 1,  "the variable should be missing in '" & to_String (Errors) & "' ... failed !");
      assert (count (Errors, "reference to `Ada_total'") = 0,   "the function of the wrapper should be found ... failed !");
      assert (error_Count   (to_String (Errors)) = 0,    "there should be no other errors in '" & to_String (Errors) & "' ... failed !");

      compile (Errors, Failed, Libraries => "");     -- So it is not linked.

      assert (not Failed,    "the binding should compile, with '" & to_String (Errors) & "' ... failed !");
      assert (Errors = "",   "there should be no errors, not '" & to_String (Errors) & "' ... failed !");

      -- With a body which the run wrote ('-thicken'), of a form which takes a string of Ada.
      --
      save (Folder & "/include/foo.h",  "double cos (double x);" & LF);
      save (Folder & "/foo_wrap.c",     "#include ""foo.h""" & LF & "double Ada_cos (double x) { return cos (x); }" & LF);
      save (Folder & "/foo_c-binding.ads",  "package foo_c.Binding is"                                         & LF
                                          & "   function cos (x : Long_Float) return Long_Float;"              & LF
                                          & "   pragma Import (C, cos, ""Ada_cos"");"                          & LF
                                          & "   function cos_of (x : standard.String) return Long_Float;"      & LF     -- Which needs its body.
                                          & "   procedure unbound_virtual_1;"                                  & LF     -- Which no library has, and
                                          & "   pragma Import (CPP, unbound_virtual_1, ""unbound"");"          & LF     -- which holds a place.
                                          & "end foo_c.Binding;"                                               & LF);
      save (Folder & "/foo_c-binding.adb",  "package body foo_c.Binding is"                                    & LF
                                          & "   function cos_of (x : standard.String) return Long_Float"       & LF
                                          & "   is (cos (Long_Float'Value (x)));"                              & LF
                                          & "end foo_c.Binding;"                                               & LF);

      compile (Errors, Failed, Libraries => "m");     -- A bare name.

      assert (not Failed,    "the binding should link, with '" & to_String (Errors) & "' ... failed !");
      assert (Errors = "",   "there should be no errors, not '" & to_String (Errors) & "' ... failed !");

      -- The projects which are written build the binding, as a static library and as a shared
      -- one, for that of a program to 'with', which is linked with its library.
      --
      declare
         the_Plan      : constant Plan   := to_Plan (Filename  => Folder & "/foo.i",
                                                     Options   => "-I" & Folder & "/include",
                                                     Messages  => "Creating package 'foo_c'"              & LF
                                                                & "Creating package 'foo_c.Binding'"      & LF
                                                                & "Creating package body 'foo_c.Binding'" & LF
                                                                & "Creating package 'foo_c.User'"         & LF,
                                                     Since     => Since,
                                                     Support   => Support,
                                                     Libraries => "m");
         Program       : constant String := scratch_Folder & "/program";
         the_Generator :          swig4ada_GUI.Generator.Item;
         Output        :          unbounded_String;
      begin
         assert (write_Projects (the_Plan, Folder => scratch_Folder & "/data"),   "the projects should be written ... failed !");

         save (Program & "/program.gpr",   "with """ & Folder & "/foo_c.gpr"";"                            & LF
                                         & "project Program is"                                           & LF
                                         & "   for Main       use (""program.adb"");"                     & LF
                                         & "   for Object_Dir use ""build"";"                             & LF
                                         & "   for Exec_Dir   use ""."";"                                 & LF
                                         & "end Program;"                                                 & LF);
         save (Program & "/program.adb",   "with foo_c.Binding, ada.Text_IO;"                             & LF
                                         & "procedure Program is"                                         & LF
                                         & "begin"                                                        & LF
                                         & "   ada.Text_IO.put_Line (Long_Float'Image (foo_c.Binding.cos (0.0)));" & LF
                                         & "   ada.Text_IO.put_Line (Long_Float'Image (foo_c.Binding.cos_of (""0.0"")));" & LF
                                         & "end Program;"                                                 & LF);

         for Kind of swig4ada_GUI.Filenames.Vector' (["static", "relocatable"])
         loop
            Output := null_unbounded_String;
            the_Generator.run ("gprbuild -q -p -P program.gpr -XLIBRARY_TYPE=" & Kind, in_Folder => Program);
            finish (the_Generator, Output);

            assert (the_Generator.exit_Status = 0,   "the program should build as " & Kind & ", not with '" & to_String (Output) & "' ... failed !");

            Output := null_unbounded_String;
            the_Generator.run (Program & "/program", in_Folder => Program);
            finish (the_Generator, Output);

            assert (Output = " 1.00000000000000E+00" & LF & " 1.00000000000000E+00" & LF,
                    "the program should tell cos (0.0) twice, not '" & to_String (Output) & "' ... failed !");
         end loop;
      end;

      -- Where Alire provides the crate 'swig4ada_support', whose project is no library, the
      -- binding's project withs that by name, as a program's crate finds it, and is static.
      --
      declare
         Variable      : constant String  := "SWIG4ADA_SUPPORT_ALIRE_PREFIX";
         prior_Prefix  : constant String  := ada.environment_Variables.Value  (Variable,           Default => "");
         prior_Path    : constant String  := ada.environment_Variables.Value  ("GPR_PROJECT_PATH", Default => "");
         prefix_Set    : constant Boolean := ada.environment_Variables.exists (Variable);
         path_Set      : constant Boolean := ada.environment_Variables.exists ("GPR_PROJECT_PATH");
         Crate         : constant String  := scratch_Folder & "/crate";
         Program       : constant String  := scratch_Folder & "/crate_program";
         the_Generator :          swig4ada_GUI.Generator.Item;
         Output        :          unbounded_String;


         procedure restore
         is
         begin
            if prefix_Set
            then   ada.environment_Variables.set   (Variable, prior_Prefix);
            else   ada.environment_Variables.clear (Variable);
            end if;

            if path_Set
            then   ada.environment_Variables.set   ("GPR_PROJECT_PATH", prior_Path);
            else   ada.environment_Variables.clear ("GPR_PROJECT_PATH");
            end if;
         end restore;

      begin
         save (Crate & "/source/swig.ads",       "package swig is" & LF & "   Crate : constant Boolean := True;" & LF & "end swig;" & LF);
         save (Crate & "/swig4ada_support.gpr",  "project swig4ada_Support is"                      & LF     -- As the crate's, no library.
                                               & "   for Source_Dirs use (""source"");"             & LF
                                               & "   for Object_Dir  use ""build"";"                & LF
                                               & "end swig4ada_Support;"                            & LF);

         ada.environment_Variables.set (Variable,           Crate);
         ada.environment_Variables.set ("GPR_PROJECT_PATH", Crate);

         declare
            the_Plan : constant Plan := to_Plan (Filename  => Folder & "/foo.i",
                                                 Options   => "-I" & Folder & "/include",
                                                 Messages  => "Creating package 'foo_c'"              & LF
                                                            & "Creating package 'foo_c.Binding'"      & LF
                                                            & "Creating package body 'foo_c.Binding'" & LF
                                                            & "Creating package 'foo_c.User'"         & LF,
                                                 Since     => Since,
                                                 Support   => crate_Support,
                                                 Libraries => "m");
         begin
            assert (the_Plan.Crate,   "the plan should be of the crate ... failed !");
            assert (write_Projects (the_Plan, Folder => scratch_Folder & "/crate_data"),   "the projects should be written ... failed !");
            assert (not ada.Directories.exists (scratch_Folder & "/crate_data"),            "none of the support packages should be ... failed !");
         end;

         save (Program & "/program.gpr",   "with """ & Folder & "/foo_c.gpr"";"                            & LF
                                         & "project Program is"                                           & LF
                                         & "   for Main       use (""program.adb"");"                     & LF
                                         & "   for Object_Dir use ""build"";"                             & LF
                                         & "   for Exec_Dir   use ""."";"                                 & LF
                                         & "end Program;"                                                 & LF);
         save (Program & "/program.adb",   "with foo_c.Binding, swig, ada.Text_IO;"                       & LF
                                         & "procedure Program is"                                         & LF
                                         & "begin"                                                        & LF
                                         & "   ada.Text_IO.put_Line (Long_Float'Image (foo_c.Binding.cos (0.0)));" & LF
                                         & "   ada.Text_IO.put_Line (Boolean'Image (swig.Crate));"        & LF     -- The crate's packages.
                                         & "end Program;"                                                 & LF);

         the_Generator.run ("gprbuild -q -p -P program.gpr", in_Folder => Program);
         finish (the_Generator, Output);

         assert (the_Generator.exit_Status = 0,   "the program should build on the crate, not with '" & to_String (Output) & "' ... failed !");

         Output := null_unbounded_String;
         the_Generator.run (Program & "/program", in_Folder => Program);
         finish (the_Generator, Output);

         assert (Output = " 1.00000000000000E+00" & LF & "TRUE" & LF,
                 "the program should tell cos (0.0) and the crate's, not '" & to_String (Output) & "' ... failed !");
         restore;

      exception
         when others =>
            restore;
            raise;
      end;

      -- A body which an earlier run left beside a spec which allows none, as GNAT finds a body
      -- by its name, so that the project of the binding would not build.
      --
      save (Folder & "/foo_c-user.adb",   "package body foo_c.User is"       & LF & "end foo_c.User;" & LF);

      compile (Errors, Failed, Libraries => "m");

      assert (Failed,   "the body which is left should be told of ... failed !");
      assert (Index (Errors, "foo_c-user.adb:1:01: error: spec of this package does not allow a body") > 0,
              "the body which is left should be told of in '" & to_String (Errors) & "' ... failed !");
      assert (Index (Errors, "foo_c-binding.adb") = 0,   "the body which the run wrote should compile, not as in '" & to_String (Errors) & "' ... failed !");

      ada.Directories.delete_File (Folder & "/foo_c-user.adb");

      -- A function which the header declares only where a compiler does not see it, as gc's
      -- GC_noop1, where '__GNUC__' is not defined.
      --
      save (Folder & "/include/foo.h",  "#ifndef __GNUC__" & LF & "void hidden (int a);" & LF & "#endif" & LF);
      save (Folder & "/foo_wrap.c",     "#include ""foo.h""" & LF & "void Ada_hidden (int a) { hidden (a); }" & LF);

      compile (Errors, Failed, Libraries => "");

      assert (Failed,   "the wrapper should not compile ... failed !");

      declare
         First : constant Natural := Index (Errors, ": error: ");
         Error : constant String  := (if First = 0 then ""
                                                   else Slice (Errors, Index (Errors, [1 => LF], From => First, Going => ada.Strings.Backward) + 1,
                                                                       Index (Errors, [1 => LF], From => First) - 1));
      begin
         assert (undeclared_Name (Error) = "hidden",   "'hidden' should be told of in '" & to_String (Errors) & "' ... failed !");
      end;
   end compile_Test;



   prior_Configuration : unbounded_String;


   overriding
   procedure set_Up (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      prior_Configuration := to_unbounded_String (ada.environment_Variables.Value ("XDG_CONFIG_HOME", Default => ""));
      make_scratch_Folder;
      ada.environment_Variables.set ("XDG_CONFIG_HOME", scratch_Folder & "/config");     -- Else the user's own options would be altered.
   end set_Up;



   overriding
   procedure tear_Down (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      if prior_Configuration = ""
      then   ada.environment_Variables.clear ("XDG_CONFIG_HOME");
      else   ada.environment_Variables.set   ("XDG_CONFIG_HOME", to_String (prior_Configuration));
      end if;

      rid_scratch_Folder;
   end tear_Down;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Compiler Tests");

      Framework.add_test_Routine (T, Names_Test   'Access, "Names Test");
      Framework.add_test_Routine (T, Plan_Test    'Access, "Plan Test");
      Framework.add_test_Routine (T, project_Test 'Access, "project Test");
      Framework.add_test_Routine (T, check_Units_Test'Access, "check Units Test");
      Framework.add_test_Routine (T, binding_Project_Test'Access, "binding Project Test");
      Framework.add_test_Routine (T, support_Project_Test'Access, "support Project Test");
      Framework.add_test_Routine (T, support_Within_Test 'Access, "support Within Test");
      Framework.add_test_Routine (T, crate_Support_Test  'Access, "crate Support Test");
      Framework.add_test_Routine (T, Commands_Test'Access, "Commands Test");
      Framework.add_test_Routine (T, Errors_Test  'Access, "Errors Test");
      Framework.add_test_Routine (T, Missing_Test 'Access, "Missing Test");
      Framework.add_test_Routine (T, Undeclared_Test'Access, "Undeclared Test");
      Framework.add_test_Routine (T, Incomplete_Test'Access, "Incomplete Test");
      Framework.add_test_Routine (T, Handle_Test    'Access, "Handle Test");
      Framework.add_test_Routine (T, Platform_Test  'Access, "Platform Test");
      Framework.add_test_Routine (T, swig_Platform_Test'Access, "swig Platform Test");
      Framework.add_test_Routine (T, swig_Exceptions_Test'Access, "swig Exceptions Test");
      Framework.add_test_Routine (T, swig_Library_Test'Access, "swig Library Test");
      Framework.add_test_Routine (T, swig_Queries_Test'Access, "swig Queries Test");
      Framework.add_test_Routine (T, Unknown_Test   'Access, "Unknown Test");
      Framework.add_test_Routine (T, Limits_Test    'Access, "Limits Test");
      Framework.add_test_Routine (T, search_Folders_Test'Access, "search Folders Test");
      Framework.add_test_Routine (T, library_File_Test  'Access, "library File Test");
      Framework.add_test_Routine (T, compile_Test 'Access, "compile Test");
   end initialize;


end swig4ada_GUI_Tests.Compiler;
