with
     swig4ada_GUI.Generator,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Generator
is
   use
        Ahven,
        swig4ada_GUI.Generator,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   -------------
   --- Arguments
   --

   procedure check (Options : in String;   Expected : in String)
   --
   -- The Expected arguments are each within square brackets.
   --
   is
      the_Arguments : GNAT.OS_Lib.Argument_List := to_Arguments (Options);
      Actual        : unbounded_String;
   begin
      for Each of the_Arguments
      loop
         append (Actual, "[" & Each.all & "]");
         GNAT.OS_Lib.free (Each);
      end loop;

      assert (Actual = Expected,   "'" & Options & "' gives " & to_String (Actual) & " ... failed !");
   end check;



   procedure Arguments_Test
   is
   begin
      check ("",                     "");
      check ("   ",                  "");
      check ("-c++",                 "[-c++]");
      check ("  -c++   -I../inc ",   "[-c++][-I../inc]");
   end Arguments_Test;



   procedure quoted_Arguments_Test
   is
   begin
      check ("-outdir ""../out dir"" -c++",   "[-outdir][../out dir][-c++]");
      check ("-DA=""b c""",                   "[-DA=b c]");
      check ("'a ""b"" c' ""it's""",          "[a ""b"" c][it's]");
      check ("a """" b",                      "[a][][b]");
      check ("""never ended",                 "[never ended]");
   end quoted_Arguments_Test;



   procedure escaped_Arguments_Test
   is
   begin
      check ("a\ b c",           "[a b][c]");
      check ("-DS=\""q\""",      "[-DS=""q""]");
      check ("""a \"" b""",      "[a "" b]");
      check ("'a\b'",            "[a\b]");
      check ("a\\b",             "[a\b]");
   end escaped_Arguments_Test;



   procedure to_Option_Test
   is
      procedure check_back (Argument : in String)
      is
      begin
         check (to_Option (Argument), Expected => "[" & Argument & "]");
      end check_back;

   begin
      assert (to_Option ("-I/usr/include") = "-I/usr/include",   "quotes are not needed ... failed !");

      check_back ("-I/usr/include");
      check_back ("-I/my lib/it's ""here""");
      check_back ("a\ b");
      check_back ("");
   end to_Option_Test;



   ----------
   --- Runs
   --
   -- These run a script in the place of swig4ada.
   --

   procedure Script_is (Now : in String)
   is
      Filename : constant String := scratch_Folder & "/swig4ada";
   begin
      swig4ada_GUI.text_File.save (Filename, "#!/bin/sh" & LF & Now & LF);
      GNAT.OS_Lib.set_Executable  (Filename);

      ada.environment_Variables.set ("PATH", scratch_Folder & ":/usr/bin:/bin");
   end Script_is;



   procedure finish (the_Generator : in out Item;   Output : out unbounded_String)
   is
      Part : unbounded_String;
   begin
      Output := null_unbounded_String;

      for Each in 1 .. 1_000     -- Ten seconds.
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
      fail ("the run should have ended ... failed !");
   end finish;



   procedure run_Test
   is
      use ada.Directories;

      Folder        : constant String := scratch_Folder & "/a folder";
      prior_Folder  : constant String := current_Directory;

      the_Generator : Item;
      Output        : unbounded_String;
   begin
      create_Directory (Folder);
      Script_is ("pwd; for each in ""$@""; do echo ""[$each]""; done; echo to error >&2");

      the_Generator.start (Filename => Folder & "/foo.i",
                           Options  => "-c++ -I""../my inc""");

      assert (the_Generator.is_Running,            "the run should have started ... failed !");
      assert (current_Directory = prior_Folder,    "the folder should be put back ... failed !");

      finish (the_Generator, Output);

      assert (Output = Folder & LF & "[-ada]" & LF & "[-c++]" & LF & "[-I../my inc]" & LF & "[foo.i]" & LF & "to error" & LF,
              "the output is '" & to_String (Output) & "' ... failed !");
      assert (the_Generator.exit_Status = 0,       "the run should succeed ... failed !");
   end run_Test;



   procedure failed_run_Test
   is
      the_Generator : Item;
      Output        : unbounded_String;
   begin
      Script_is ("echo no good; exit 3");

      the_Generator.start (scratch_Folder & "/foo.i", Options => "");
      finish (the_Generator, Output);

      assert (Output = "no good" & LF,           "the output is '" & to_String (Output) & "' ... failed !");
      assert (the_Generator.exit_Status = 3,     "the exit status is" & the_Generator.exit_Status'Image & " ... failed !");

      -- The same generator may be run again.
      --
      Script_is ("exit 0");

      the_Generator.start (scratch_Folder & "/foo.i", Options => "");
      finish (the_Generator, Output);

      assert (the_Generator.exit_Status = 0,     "the second run should succeed ... failed !");
   end failed_run_Test;



   procedure stop_Test
   is
      the_Generator : Item;
   begin
      Script_is ("exec sleep 60");

      the_Generator.start (scratch_Folder & "/foo.i", Options => "");
      the_Generator.stop;     -- Waits for the process to end, so the test would time out were it not killed.

      assert (not the_Generator.is_Running,   "the run should have stopped ... failed !");
   end stop_Test;



   procedure not_found_Test
   is
      the_Generator : Item;
   begin
      ada.environment_Variables.set ("PATH", scratch_Folder);

      begin
         the_Generator.start (scratch_Folder & "/foo.i", Options => "");
         fail ("'not_Found' should be raised ... failed !");

      exception
         when not_Found =>
            null;
      end;

      assert (not the_Generator.is_Running,   "nothing should be running ... failed !");
   end not_found_Test;



   procedure library_Folder_Test
   is
   begin
      Script_is ("if [ ""$1"" = -swiglib ]; then echo /a/lib; fi");
      assert (library_Folder = "/a/lib",   "the library is '" & library_Folder & "' ... failed !");

      Script_is ("echo /a/lib; exit 1");
      assert (library_Folder = "",         "a run which fails tells of no library ... failed !");

      ada.environment_Variables.set ("PATH", scratch_Folder & "/none");
      assert (library_Folder = "",         "where there is no swig4ada, there is no library ... failed !");
   end library_Folder_Test;



   prior_Path : unbounded_String;


   overriding
   procedure set_Up (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      prior_Path := to_unbounded_String (ada.environment_Variables.Value ("PATH"));
      make_scratch_Folder;
   end set_Up;



   overriding
   procedure tear_Down (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      ada.environment_Variables.set ("PATH", to_String (prior_Path));
      rid_scratch_Folder;
   end tear_Down;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Generator Tests");

      Framework.add_test_Routine (T, Arguments_Test        'Access, "Arguments Test");
      Framework.add_test_Routine (T, quoted_Arguments_Test 'Access, "quoted Arguments Test");
      Framework.add_test_Routine (T, escaped_Arguments_Test'Access, "escaped Arguments Test");
      Framework.add_test_Routine (T, to_Option_Test        'Access, "to_Option Test");
      Framework.add_test_Routine (T, run_Test              'Access, "run Test");
      Framework.add_test_Routine (T, failed_run_Test       'Access, "failed run Test");
      Framework.add_test_Routine (T, stop_Test             'Access, "stop Test");
      Framework.add_test_Routine (T, not_found_Test        'Access, "not found Test");
      Framework.add_test_Routine (T, library_Folder_Test   'Access, "library Folder Test");
   end initialize;


end swig4ada_GUI_Tests.Generator;
