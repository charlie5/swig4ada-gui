with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Generator,
     swig4ada_GUI.Pretty,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Pretty
is
   use
        Ahven,
        swig4ada_GUI.Pretty,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   -- These run scripts in the place of the printers, from the scratch folder, which comes first
   -- on the PATH, else alone where the printers are looked for.


   procedure Program_is (Name : in String;   Script : in String)
   is
      Filename : constant String := scratch_Folder & "/bin/" & Name;
   begin
      ada.Directories.create_Path (scratch_Folder & "/bin");
      swig4ada_GUI.text_File.save (Filename, "#!/bin/sh" & LF & Script & LF);
      GNAT.OS_Lib.set_Executable  (Filename);
   end Program_is;



   prior_Path : unbounded_String;


   procedure Path_is_Scripts (Alone : in Boolean)
   is
   begin
      ada.environment_Variables.set ("PATH", scratch_Folder & "/bin" & (if Alone then "" else ":" & to_String (prior_Path)));
   end Path_is_Scripts;



   procedure Printers_Test
   --
   -- Those of Ada and of C, and of C++, as the PATH has them, the first of each which it has.
   --
   is
   begin
      ada.Directories.create_Path (scratch_Folder & "/bin");
      Path_is_Scripts (Alone => True);

      assert (ada_Printer         = "",             "no printer of Ada ... failed !");
      assert (c_Printer (False)   = "",             "no printer of C ... failed !");

      Program_is ("gnatformat", "exit 0");
      Program_is ("indent",     "exit 0");

      assert (ada_Printer         = "gnatformat",   "gnatformat, where there is no gnatpp ... failed !");
      assert (c_Printer (False)   = "indent",       "GNU's indent, of C ... failed !");
      assert (c_Printer (True)    = "",             "not GNU's indent, of C++ ... failed !");

      Program_is ("gnatpp", "exit 0");
      Program_is ("astyle", "exit 0");

      assert (ada_Printer         = "gnatpp",       "gnatpp ahead of gnatformat ... failed !");
      assert (c_Printer (False)   = "astyle",       "astyle ahead of indent ... failed !");
      assert (c_Printer (True)    = "astyle",       "astyle, of C++ ... failed !");

      Program_is ("clang-format", "exit 0");

      assert (c_Printer (False)   = "clang-format", "clang-format ahead of the others ... failed !");
      assert (c_Printer (True)    = "clang-format", "clang-format, of C++ ... failed !");
   end Printers_Test;



   function Count_of (Mark : in String;   Filename : in String) return Natural
   is (ada.Strings.fixed.Count (swig4ada_GUI.text_File.load (Filename), Mark));



   procedure run (Command : in String;   Status : out Integer;   Output : out unbounded_String)
   is
      the_Generator : swig4ada_GUI.Generator.Item;
      Part          : unbounded_String;
   begin
      Output := null_unbounded_String;
      the_Generator.run (Command, in_Folder => scratch_Folder);

      for Each in 1 .. 2_000     -- Twenty seconds.
      loop
         the_Generator.gather (Part);
         append (Output, Part);

         if not the_Generator.is_Running
         then
            Status := the_Generator.exit_Status;
            return;
         end if;

         delay 0.01;
      end loop;

      the_Generator.stop;
      Status := -1;
      fail ("the printers should have ended ... failed !");
   end run;



   procedure lay_out_Test
   --
   -- Each unit is laid out once, whatever its name, as is the wrapper, and a program which fails
   -- on one leaves the others laid out.
   --
   is
      Folder  : constant String := scratch_Folder & "/a folder";
      Wrapper : constant String := Folder & "/geo_wrap.cxx";
      Units   : swig4ada_GUI.Filenames.Vector;
      Status  : Integer;
      Output  : unbounded_String;
   begin
      ada.Directories.create_Path (Folder);
      Program_is ("gnatpp",       "for f in ""$@""; do case $f in -*) ;; */bad.ads) echo ""Syntax errors in $f""; s=1;; *) echo '-- laid out' >> ""$f"";; esac; done; exit ${s:-0}");
      Program_is ("clang-format", "for f in ""$@""; do case $f in -*) ;; *) echo '// laid out' >> ""$f"";; esac; done");
      Path_is_Scripts (Alone => False);

      for Each in 1 .. 40
      loop
         Units.append (Folder & "/geo_c-unit_" & ada.Strings.fixed.Trim (Each'Image, ada.Strings.Left) & ".ads");
      end loop;

      Units.append (Folder & "/geo_c-it's ""a"" unit.ads");
      Units.append (Folder & "/geo_c-binding.adb");

      for Each of Units
      loop
         swig4ada_GUI.text_File.save (Each, "package p is end p;" & LF);
      end loop;

      swig4ada_GUI.text_File.save (Wrapper, "int f (void);" & LF);

      run (Command (Units, Wrapper, ada_Program => "gnatpp", c_Program => "clang-format"), Status, Output);

      assert (Status = 0,   "the printers should succeed, but gave " & to_String (Output) & " ... failed !");

      for Each of Units
      loop
         assert (Count_of ("-- laid out", Each) = 1,   Each & " should be laid out once ... failed !");
      end loop;

      assert (Count_of ("// laid out", Wrapper) = 1,   "the wrapper should be laid out once ... failed !");

      -- One which fails.
      --
      Units.append (Folder & "/bad.ads");
      swig4ada_GUI.text_File.save (Folder & "/bad.ads", "package bad is" & LF);

      run (Command (Units, Wrapper, ada_Program => "gnatpp", c_Program => "clang-format"), Status, Output);

      assert (Status /= 0,                                           "a printer which fails should fail the command ... failed !");
      assert (Count_of ("-- laid out", Units.first_Element) = 2,     "the others should be laid out still ... failed !");
      assert (Count_of ("// laid out", Wrapper)             = 2,     "the wrapper should be laid out still ... failed !");
      assert (Report (to_String (Output)) = "Pretty printing: Syntax errors in " & Folder & "/bad.ads" & LF,
              "the report is '" & Report (to_String (Output)) & "' ... failed !");

      -- The wrapper alone, and the units alone.
      --
      run (Command (Units => [], Wrapper => Wrapper, ada_Program => "gnatpp", c_Program => "clang-format"), Status, Output);

      assert (Status = 0 and Count_of ("// laid out", Wrapper) = 3,                  "the wrapper alone ... failed !");

      Units.delete_Last;
      run (Command (Units, Wrapper => "", ada_Program => "gnatpp", c_Program => "clang-format"), Status, Output);

      assert (Status = 0 and Count_of ("-- laid out", Units.last_Element) = 3,       "the units alone ... failed !");
      assert (Count_of ("// laid out", Wrapper) = 3,                                 "not the wrapper ... failed !");
   end lay_out_Test;



   procedure indent_Test
   --
   -- GNU's indent, which writes the file which it lays out elsewhere, as it would keep a copy.
   --
   is
      Wrapper : constant String := scratch_Folder & "/geo_wrap.c";
      Status  : Integer;
      Output  : unbounded_String;
   begin
      Program_is ("indent", "[ ""$1"" = -st ] || exit 2; cat ""$2"" && echo '/* indented */'");
      Path_is_Scripts (Alone => False);

      swig4ada_GUI.text_File.save (Wrapper, "int f (void);" & LF);

      run (Command (Units => [], Wrapper => Wrapper, ada_Program => "", c_Program => "indent"), Status, Output);

      assert (Status = 0,                                              "indent should succeed ... failed !");
      assert (swig4ada_GUI.text_File.load (Wrapper) = "int f (void);" & LF & "/* indented */" & LF,
              "the wrapper is '" & swig4ada_GUI.text_File.load (Wrapper) & "' ... failed !");
      assert (not ada.Directories.exists (Wrapper & ".pp"),            "no copy should be left ... failed !");

      Program_is ("indent", "echo half; exit 1");
      run (Command (Units => [], Wrapper => Wrapper, ada_Program => "", c_Program => "indent"), Status, Output);

      assert (Status /= 0,                                             "indent should fail ... failed !");
      assert (swig4ada_GUI.text_File.load (Wrapper) = "int f (void);" & LF & "/* indented */" & LF,
              "the wrapper should be as it was ... failed !");
      assert (not ada.Directories.exists (Wrapper & ".pp"),            "no copy should be left, of a failure ... failed !");
   end indent_Test;



   procedure nothing_Test
   --
   -- No command where there is no printer for what there is, or nothing for one to do.
   --
   is
      Units : constant swig4ada_GUI.Filenames.Vector := ["/a/geo_c.ads"];
   begin
      assert (Command (Units, "/a/w.c", ada_Program => "",       c_Program => "")       = "",   "no printers ... failed !");
      assert (Command ([],    "",       ada_Program => "gnatpp", c_Program => "indent") = "",   "nothing to lay out ... failed !");
      assert (Command (Units, "",       ada_Program => "",       c_Program => "indent") = "",   "no printer of Ada, and no wrapper ... failed !");
      assert (Command (Units, "/a/w.c", ada_Program => "gnat",   c_Program => "cat")    = "",   "programs not known ... failed !");
   end nothing_Test;



   procedure Printers_Text_Test
   is
      Specs  : constant swig4ada_GUI.Filenames.Vector := ["/a/geo_c.ads", "/a/geo_c-binding.ads"];
      Both   : constant swig4ada_GUI.Filenames.Vector := ["/a/geo_c.ads", "/a/geo_c-binding.adb"];
      Bodies : constant swig4ada_GUI.Filenames.Vector := ["/a/geo_c-binding.adb"];


      procedure check (Actual : in String;   Expected : in String)
      is
      begin
         assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
      end check;

   begin
      check (Printers (Specs,  "/a/w.cxx", "gnatpp",          "clang-format"),   "the specs by gnatpp and the wrapper by clang-format");
      check (Printers (Both,   "",         "/opt/bin/gnatpp", "clang-format"),   "the specs and bodies by gnatpp");
      check (Printers (Bodies, "/a/w.c",   "gnatformat",      ""),               "the bodies by gnatformat");
      check (Printers ([],     "/a/w.c",   "gnatpp",          "indent"),         "the wrapper by indent");
      check (Printers (Specs,  "/a/w.c",   "",                ""),               "");
   end Printers_Text_Test;



   procedure Report_Test
   is
   begin
      assert (Report ("") = "",   "no output, no report ... failed !");
      assert (Report (  "Info: AdaCore provides a new formatter GNATformat, currently in beta. This will supersede GNATpp when leaving the beta program." & LF
                      & "-----" & LF & LF
                      & "Syntax errors in bad.ads" & LF
                      & "2:16: Cannot parse <param_specs>" & LF)
              =   "Pretty printing: Syntax errors in bad.ads" & LF
                & "Pretty printing: 2:16: Cannot parse <param_specs>" & LF,
              "gnatpp's note should be left out, and each line marked ... failed !");
   end Report_Test;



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
      T.set_Name ("Pretty Tests");

      Framework.add_test_Routine (T, Printers_Test     'Access, "Printers Test");
      Framework.add_test_Routine (T, lay_out_Test      'Access, "lay out Test");
      Framework.add_test_Routine (T, indent_Test       'Access, "indent Test");
      Framework.add_test_Routine (T, nothing_Test      'Access, "nothing Test");
      Framework.add_test_Routine (T, Printers_Text_Test'Access, "Printers Text Test");
      Framework.add_test_Routine (T, Report_Test       'Access, "Report Test");
   end initialize;


end swig4ada_GUI_Tests.Pretty;
