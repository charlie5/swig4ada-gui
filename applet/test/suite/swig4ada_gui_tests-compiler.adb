with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Generator,
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Calendar,
     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Compiler
is
   use
        Ahven,
        swig4ada_GUI.Compiler,
        ada.Strings.unbounded;

   use type
        swig4ada_GUI.Filenames.Vector,
        Command_Vector;

   LF : constant Character := ada.Characters.latin_1.LF;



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
      check (wrapper_Name ("/a/foo.i", ""),                                "/a/foo_wrap.c");
      check (wrapper_Name ("/a/foo.i", "-c++"),                            "/a/foo_wrap.cxx");
      check (wrapper_Name ("/a/foo.i", "-c++ -outdir out"),                "/a/foo_wrap.cxx");     -- Not with the specs.
      check (wrapper_Name ("/a/foo.i", "-o gen/foo.cpp -outdir /b"),       "/a/gen/foo.cpp");
      check (wrapper_Name ("/a/b c/foo.i", "-o ""../x y/w.c"""),           "/a/x y/w.c");

      check (specs_Folder ("/a/foo.i", ""),                                "/a");
      check (specs_Folder ("/a/foo.i", "-c++ -outdir out"),                "/a/out");
      check (specs_Folder ("/a/foo.i", "-o gen/foo.cpp -outdir /b"),       "/b");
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
                                    & "Ada binding generated."              & LF;
      Since    : constant Time   := Clock;
      Specs    : constant swig4ada_GUI.Filenames.Vector := ["shop_c.ads",
                                                            "shop_c-binding.ads",
                                                            "shop_c-till.ads",
                                                            "shop_c-till-guards.ads",
                                                            "shop_cx.ads",           -- Not a child of 'shop_c'.
                                                            "other.ads",
                                                            "shop_c-old.ads"];       -- Left from an earlier run.
      the_Plan :          Plan;
   begin
      save (Folder & "/shop.i",   "%module shop_c"         & LF
                                & "%import ""geo.i"""      & LF     -- Found from a '-I' folder.
                                & "%import ""base.i"""     & LF     -- Found beside it.
                                & "%import ""missing.i"""  & LF
                                & "%import ""stdio.h"""    & LF);   -- Not a module.

      save (scratch_Folder & "/geo/geo.i", "%module geo_c");
      save (Folder         & "/base.i",    "%module base_c");
      swig4ada_GUI.saved_Options.Options_are ("-outdir geo_out", for_File => scratch_Folder & "/geo/geo.i");

      for Each of Specs
      loop
         save (Folder & "/out/" & Each, "");
      end loop;

      set_File_Last_Modify_Time_Stamp (Folder & "/out/shop_c-old.ads", GM_Time_Of (2001, 1, 1, 0, 0, 0));

      the_Plan := to_Plan (Filename => Folder & "/shop.i",
                           Options  => "-c++ -I../geo -DX=1 -outdir out",
                           Messages => Messages,
                           Since    => Since,
                           Support  => Support);

      check  (to_String (the_Plan.Wrapper), Folder & "/shop_wrap.cxx");
      assert (the_Plan.is_CPP,   "the wrapper is of C++ ... failed !");

      assert (the_Plan.Switches = ["-I" & scratch_Folder & "/geo", "-DX=1", "-I" & Folder],
              "the switches of the wrapper ... failed !");

      assert (the_Plan.Specs = ["shop_c-binding.ads", "shop_c-till-guards.ads", "shop_c-till.ads", "shop_c.ads"],
              "the specs ... failed !");

      assert (the_Plan.Folders = [Folder & "/out", scratch_Folder & "/geo/geo_out", Folder, Support],
              "the folders of the specs ... failed !");
   end Plan_Test;



   procedure project_Test
   is
      the_Plan : Plan;
   begin
      the_Plan.Folders := ["/a/out", "/b/my ""lib"""];

      check (project_Text (the_Plan),
               "project Check is"                                                                            & LF
             & "   for Languages   use (""Ada"");"                                                           & LF
             & "   for Source_Dirs use (""/a/out"","                                                         & LF
             & "                        ""/b/my """"lib"""""");"                                             & LF
             & "   for Object_Dir  use ""objects"";"                                                         & LF
             &                                                                                                 LF
             & "   package Compiler is"                                                                      & LF
             & "      for Default_Switches (""Ada"") use (""-gnatc"", ""-gnat2022"", ""-gnatws"", ""-gnatef"");" & LF
             & "   end Compiler;"                                                                            & LF
             & "end Check;"                                                                                  & LF);
   end project_Test;



   procedure Commands_Test
   is
      the_Plan : Plan;
   begin
      the_Plan.Wrapper  := to_unbounded_String ("/a/my lib/foo_wrap.c");
      the_Plan.Switches := ["-I/a/inc", "-DX=1", "-I/a/my lib"];

      assert (Commands (the_Plan, Project => "/t/check.gpr")
              = ["env LC_ALL=C gcc -c -w -fdiagnostics-plain-output -I/a/inc -DX=1 ""-I/a/my lib"" ""/a/my lib/foo_wrap.c"" -o /t/wrapper.o"],
              "the commands of a binding with no specs ... failed !");

      the_Plan.is_CPP := True;
      the_Plan.Specs  := ["foo_c.ads", "foo_c-binding.ads"];

      assert (Commands (the_Plan, Project => "/t/check.gpr")
              = ["env LC_ALL=C g++ -fno-access-control -c -w -fdiagnostics-plain-output -I/a/inc -DX=1 ""-I/a/my lib"" ""/a/my lib/foo_wrap.c"" -o /t/wrapper.o",
                 "env LC_ALL=C gprbuild -q -c -u -k -j0 -P /t/check.gpr foo_c.ads foo_c-binding.ads"],
              "the commands of a binding of C++ ... failed !");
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
   end Errors_Test;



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


      procedure compile (Errors : out unbounded_String;   Failed : out Boolean)
      is
         the_Plan      : constant Plan := to_Plan (Filename => Folder & "/foo.i",
                                                   Options  => "-I" & Folder & "/include",
                                                   Messages => "Creating package 'foo_c'"         & LF
                                                             & "Creating package 'foo_c.Binding'" & LF
                                                             & "Creating package 'foo_c.User'"    & LF,
                                                   Since    => Since,
                                                   Support  => Support);
         the_Generator : swig4ada_GUI.Generator.Item;
         Output        : unbounded_String;
      begin
         Failed := False;

         if ada.Directories.exists (Check)     -- As the window makes it afresh.
         then
            ada.Directories.delete_Tree (Check);
         end if;

         save (Check & "/check.gpr", project_Text (the_Plan));

         for Each of Commands (the_Plan, Project => Check & "/check.gpr")
         loop
            the_Generator.run (Each, in_Folder => Check);
            finish (the_Generator, Output);
            Failed := Failed or the_Generator.exit_Status /= 0;
         end loop;

         Errors := to_unbounded_String (Errors_in (to_String (Output), Folder));
      end compile;


      Errors : unbounded_String;
      Failed : Boolean;
   begin
      save (Folder  & "/foo.i",            "%module foo_c");
      save (Folder  & "/include/foo.h",    "int total (int a, int b);" & LF);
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

      save (Folder & "/foo_wrap.c",         "#include ""foo.h""" & LF & "int fine = 1;" & LF);
      save (Folder & "/foo_c-binding.ads",  "package foo_c.Binding is" & LF & "   X : Integer := 1;" & LF & "end foo_c.Binding;" & LF);

      compile (Errors, Failed);

      assert (not Failed,    "the binding should compile, with '" & to_String (Errors) & "' ... failed !");
      assert (Errors = "",   "there should be no errors, not '" & to_String (Errors) & "' ... failed !");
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
      Framework.add_test_Routine (T, Commands_Test'Access, "Commands Test");
      Framework.add_test_Routine (T, Errors_Test  'Access, "Errors Test");
      Framework.add_test_Routine (T, compile_Test 'Access, "compile Test");
   end initialize;


end swig4ada_GUI_Tests.Compiler;
