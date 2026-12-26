with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.Search,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.saved_Options
is
   use
        Ahven,
        swig4ada_GUI.saved_Options,

        ada.Characters.latin_1,
        ada.Directories;


   function options_File return String
   is
   begin
      return scratch_Folder & "/swig4ada_gui/options";
   end options_File;



   procedure check (Filename : in String;   Expected : in String)
   is
      Actual : constant String := Options (of_File => Filename);
   begin
      assert (Actual = Expected,   "'" & Filename & "' has options '" & Actual & "', not '" & Expected & "' ... failed !");
   end check;



   procedure recall_Test
   is
   begin
      check ("/a/foo.i", "");
      assert (not exists (options_File),   "asking for options should not make the file ... failed !");

      Options_are ("-c++ -I""../my inc""", for_File => "/a/foo.i");
      Options_are ("-DX",                  for_File => "/a/bar.i");

      check ("/a/foo.i", "-c++ -I""../my inc""");
      check ("/a/bar.i", "-DX");
      check ("/b/foo.i", "");

      Options_are ("-DY", for_File => "/a/bar.i");
      check ("/a/foo.i", "-c++ -I""../my inc""");
      check ("/a/bar.i", "-DY");
   end recall_Test;



   procedure clear_Test
   is
   begin
      Options_are ("-DX", for_File => "/a/foo.i");
      Options_are ("-DY", for_File => "/a/bar.i");
      Options_are ("  ",  for_File => "/a/foo.i");

      check ("/a/foo.i", "");
      check ("/a/bar.i", "-DY");
   end clear_Test;



   procedure Separators_Test
   --
   -- A tab or a line end must not be mistaken for those of the file of options.
   --
   is
   begin
      Options_are (" -DX" & LF & "-DY" & HT & "-DZ ", for_File => "/a/foo.i");
      check ("/a/foo.i", "-DX -DY -DZ");

      Options_are ("-DX", for_File => "/a/b" & HT & "c.i");
      check ("/a/b" & HT & "c.i", "");
      check ("/a/b",              "");
      check ("/a/foo.i",          "-DX -DY -DZ");
   end Separators_Test;



   procedure damaged_File_Test
   is
   begin
      create_Path (containing_Directory (options_File));
      swig4ada_GUI.text_File.save (options_File, "no tab" & LF & LF & "/a/foo.i" & HT & "-DLast");     -- With no last line end.

      check ("/a/foo.i", "-DLast");
      check ("no tab",   "");
   end damaged_File_Test;



   procedure support_Test
   is
   begin
      assert (support_Folder = "",   "no support folder should be known at first ... failed !");

      support_Folder_is ("/a/swig4ada");
      support_Folder_is ("/b/swig 4 ada");
      Options_are       ("-DX", for_File => "/a/foo.i");

      assert (support_Folder = "/b/swig 4 ada",   "the support folder is '" & support_Folder & "' ... failed !");
      check ("/a/foo.i", "-DX");     -- Kept apart from the options.
   end support_Test;



   procedure projects_Test
   is
      package Environment renames ada.environment_Variables;

      prior_Data : constant String := Environment.Value ("XDG_DATA_HOME", Default => "");
      prior_Home : constant String := Environment.Value ("HOME");
   begin
      Environment.set ("XDG_DATA_HOME", "/d/data");
      assert (projects_Folder = "/d/data/swig4ada_gui",   "the folder of the projects is '" & projects_Folder & "' ... failed !");

      Environment.clear ("XDG_DATA_HOME");
      Environment.set   ("HOME", "/home/a");
      assert (projects_Folder = "/home/a/.local/share/swig4ada_gui",   "the folder of the projects is '" & projects_Folder & "' ... failed !");

      Environment.set ("HOME", prior_Home);

      if prior_Data /= ""
      then
         Environment.set ("XDG_DATA_HOME", prior_Data);
      end if;
   end projects_Test;



   procedure Libraries_Test
   is
   begin
      assert (Libraries (of_File => "/a/foo.i") = "",   "no libraries should be known at first ... failed !");

      Options_are   ("-DX",            for_File => "/a/foo.i");
      Libraries_are ("-lfoo -L/a/lib", for_File => "/a/foo.i");
      Libraries_are ("-lbar",          for_File => "/a/bar.i");

      check  ("/a/foo.i", "-DX");     -- Kept apart from the options.
      assert (Libraries (of_File => "/a/foo.i") = "-lfoo -L/a/lib",   "the libraries of foo.i ... failed !");
      assert (Libraries (of_File => "/a/bar.i") = "-lbar",            "the libraries of bar.i ... failed !");

      Libraries_are ("", for_File => "/a/foo.i");
      assert (Libraries (of_File => "/a/foo.i") = "",   "the libraries of foo.i should be forgotten ... failed !");
      check  ("/a/foo.i", "-DX");
   end Libraries_Test;



   procedure place_Test
   is
      places_File : constant String := scratch_Folder & "/swig4ada_gui/places";

      procedure check_Place (Filename : in String;   Line : in Natural;   Column : in Natural)
      is
         use type swig4ada_GUI.Search.Position;

         Found : constant swig4ada_GUI.Search.Position := Place (of_File => Filename);
      begin
         assert (Found = (Line, Column),   "the place of '" & Filename & "' is" & Found.Line'Image & ":" & Found.Column'Image & " ... failed !");
      end check_Place;

   begin
      check_Place ("/a/foo.i", 0, 0);     -- None at first.

      Place_is    ((120, 5), for_File => "/a/foo.i");
      Place_is    ((7, 1),   for_File => "/a/bar.i");
      Options_are ("-DX",    for_File => "/a/foo.i");

      check_Place ("/a/foo.i", 120, 5);
      check_Place ("/a/bar.i",   7, 1);
      check       ("/a/foo.i", "-DX");     -- Kept apart from the options.
      assert (swig4ada_GUI.text_File.load (places_File) = "/a/bar.i" & HT & "7:1" & LF & "/a/foo.i" & HT & "120:5" & LF,
              "the places are written as '" & swig4ada_GUI.text_File.load (places_File) & "' ... failed !");

      Place_is    ((1, 1), for_File => "/a/foo.i");     -- The start is not kept,
      check_Place ("/a/foo.i", 0, 0);
      Place_is    ((1, 9), for_File => "/a/bar.i");     -- but a column of the first line is,
      check_Place ("/a/bar.i", 1, 9);
      Place_is    ((0, 0), for_File => "/a/bar.i");     -- and none forgets it.
      check_Place ("/a/bar.i", 0, 0);
      assert (swig4ada_GUI.text_File.load (places_File) = "",   "places are left in '" & swig4ada_GUI.text_File.load (places_File) & "' ... failed !");

      swig4ada_GUI.text_File.save (places_File, "/a/foo.i" & HT & "here" & LF);     -- Damaged.
      check_Place ("/a/foo.i", 0, 0);
   end place_Test;



   procedure layout_Test
   is
      layout_File : constant String := scratch_Folder & "/swig4ada_gui/layout";

      procedure check_Layout (Saved : in String;   Expected : in Layout)
      is
      begin
         swig4ada_GUI.text_File.save (layout_File, Saved);
         assert (Window_Layout = Expected,   "'" & Saved & "' is the wrong layout ... failed !");
      end check_Layout;

   begin
      assert (Window_Layout = (0, 0, False, 0.0, 0.0),   "a layout is known at first ... failed !");

      Window_Layout_is ((1300, 800, False, 0.6512, 0.5));
      Options_are      ("-DX", for_File => "/a/foo.i");

      assert (Window_Layout = (1300, 800, False, 0.6512, 0.5),   "the layout is not as it was kept ... failed !");
      assert (swig4ada_GUI.text_File.load (layout_File) = "width 1300" & LF & "height 800" & LF & "maximized false" & LF & "messages 0.6512" & LF & "source 0.5000" & LF,
              "the layout is written as '" & swig4ada_GUI.text_File.load (layout_File) & "' ... failed !");
      check ("/a/foo.i", "-DX");     -- Kept apart from the options.

      Window_Layout_is ((1300, 800, True, 0.6512, 0.5));
      assert (Window_Layout.Maximized,   "the window is not maximized ... failed !");

      check_Layout ("width big" & LF & "height 700" & LF & "maximized true" & LF & "messages 1.5" & LF & "source",     -- Each part which is
                    (0, 700, True, 0.0, 0.0));                                                                          -- damaged is not known,
      check_Layout ("maximized yes" & LF & "width 99999999999" & LF & "source -0.2",  (0, 0, False, 0.0, 0.0));
      check_Layout ("colour red" & LF & "width 900" & CR & LF & "height  600" & LF & "source 1" & LF & "maximized  true",     -- nor any other,
                    (900, 600, True, 0.0, 1.0));                                                                          -- but the rest are.
      check_Layout ("",  (0, 0, False, 0.0, 0.0));
   end layout_Test;



   procedure zoom_Test
   is
      zoom_File : constant String := scratch_Folder & "/swig4ada_gui/zoom";

      procedure check_Zoom (Saved : in String;   Expected : in Zoom_Percent)
      is
      begin
         swig4ada_GUI.text_File.save (zoom_File, Saved);
         assert (Zoom = Expected,   "'" & Saved & "' is a zoom of" & Zoom'Image & " ... failed !");
      end check_Zoom;

   begin
      assert (Zoom = 100,   "the zoom should be 100% at first ... failed !");

      Zoom_is (120);
      Zoom_is (90);
      Options_are ("-DX", for_File => "/a/foo.i");

      assert (Zoom = 90,   "the zoom is" & Zoom'Image & " ... failed !");
      check ("/a/foo.i", "-DX");     -- Kept apart from the options.

      check_Zoom (" 150" & CR & LF,  150);     -- With blanks and a line end of DOS.
      check_Zoom ("300",             300);     -- The ends of the range.
      check_Zoom ("50",               50);
      check_Zoom ("301",             100);     -- Out of it,
      check_Zoom ("49",              100);
      check_Zoom ("-20",             100);
      check_Zoom ("99999999999",     100);     -- even of an Integer,
      check_Zoom ("big",             100);     -- or damaged.
      check_Zoom ("",                100);
   end zoom_Test;



   procedure only_Chosen_Test
   is
      drafts_File : constant String := scratch_Folder & "/swig4ada_gui/drafts";

      procedure check_Only (Saved : in String;   Expected : in Boolean)
      is
      begin
         swig4ada_GUI.text_File.save (drafts_File, Saved);
         assert (only_Chosen = Expected,   "'" & Saved & "' is" & only_Chosen'Image & " ... failed !");
      end check_Only;

   begin
      assert (not only_Chosen,   "the functions of the other headers should be bound at first ... failed !");

      only_Chosen_is (True);
      assert (only_Chosen,   "the choice should be remembered ... failed !");

      Zoom_is (120);
      assert (only_Chosen,   "it should be kept apart from the zoom ... failed !");

      only_Chosen_is (False);
      assert (not only_Chosen,   "the choice should be remembered again ... failed !");

      check_Only (" only chosen " & CR & LF,  True);      -- With blanks and a line end of DOS.
      check_Only ("only",                     False);     -- Damaged.
      check_Only ("",                         False);
   end only_Chosen_Test;



   procedure pretty_Printing_Test
   is
      printing_File : constant String := scratch_Folder & "/swig4ada_gui/printing";

      procedure check_Printing (Saved : in String;   Expected : in Boolean)
      is
      begin
         swig4ada_GUI.text_File.save (printing_File, Saved);
         assert (pretty_Printing = Expected,   "'" & Saved & "' is" & pretty_Printing'Image & " ... failed !");
      end check_Printing;

   begin
      assert (pretty_Printing,       "what swig4ada writes should be laid out at first ... failed !");

      pretty_Printing_is (False);
      assert (not pretty_Printing,   "the choice should be remembered ... failed !");

      only_Chosen_is (True);
      assert (not pretty_Printing,   "it should be kept apart from the drafts ... failed !");

      pretty_Printing_is (True);
      assert (pretty_Printing,       "the choice should be remembered again ... failed !");

      check_Printing (" off " & CR & LF,  False);     -- With blanks and a line end of DOS.
      check_Printing ("of",               True);      -- Damaged.
      check_Printing ("",                 True);
   end pretty_Printing_Test;



   procedure recent_Test
   is
      use type swig4ada_GUI.Filenames.Vector;

      recent_File : constant String := scratch_Folder & "/swig4ada_gui/recent";


      function Image (Files : in swig4ada_GUI.Filenames.Vector) return String
      is
         Result : ada.Strings.unbounded.unbounded_String;
      begin
         for Each of Files
         loop
            ada.Strings.unbounded.append (Result, Each & "|");
         end loop;

         return ada.Strings.unbounded.to_String (Result);
      end Image;


      procedure check_Recent (Expected : in String)
      is
         Found : constant String := Image (recent_Files);
      begin
         assert (Found = Expected,   "the recent files are '" & Found & "', not '" & Expected & "' ... failed !");
      end check_Recent;


      procedure check_Written (Expected : in String)
      --
      -- Of the file, which the reading would not tell of, as it passes over what it does not
      -- take.
      --
      is
         Found : constant String := swig4ada_GUI.text_File.load (recent_File);
      begin
         assert (Found = Expected,   "the recent files were written as '" & Found & "' ... failed !");
      end check_Written;

   begin
      check_Recent ("");
      assert (not exists (recent_File),   "asking for the recent files should not make the file ... failed !");

      add_Recent ("/a/one.i");
      add_Recent ("/a/two.i");
      check_Recent ("/a/two.i|/a/one.i|");     -- The latest first.

      add_Recent ("/a/one.i");
      check_Recent ("/a/one.i|/a/two.i|");     -- Once each.
      check_Written ("/a/one.i" & LF & "/a/two.i" & LF);

      add_Recent ("/a/one.i");
      check_Recent ("/a/one.i|/a/two.i|");     -- As it was, when it is first.

      add_Recent ("");                         -- No name,
      add_Recent ("three.i");                  -- nor one which is not full,
      add_Recent ("/a/tab" & HT & ".i");       -- nor one with a tab
      add_Recent ("/a/line" & LF & ".i");      -- or a line end, is kept.
      check_Recent ("/a/one.i|/a/two.i|");
      check_Written ("/a/one.i" & LF & "/a/two.i" & LF);

      Options_are ("-DX", for_File => "/a/one.i");
      check ("/a/one.i", "-DX");               -- Kept apart from the options.

      for Each in 1 .. max_Recent + 2
      loop
         add_Recent ("/b/" & ada.Strings.fixed.trim (Each'Image, ada.Strings.Left) & ".i");
      end loop;

      assert (Natural (recent_Files.Length) = max_Recent,   "there are" & recent_Files.Length'Image & " recent files ... failed !");
      assert (recent_Files.first_Element = "/b/12.i",       "the latest is " & recent_Files.first_Element & " ... failed !");
      assert (recent_Files.last_Element  = "/b/3.i",        "the earliest is " & recent_Files.last_Element & " ... failed !");
      assert (ada.Strings.fixed.Count (swig4ada_GUI.text_File.load (recent_File), [1 => LF]) = max_Recent,
              "more than" & max_Recent'Image & " recent files were written ... failed !");

      swig4ada_GUI.text_File.save (recent_File, "/c/one.i" & CR & LF & LF & "  " & LF & "junk" & LF & "/c/two.i" & LF & "/c/one.i");     -- Damaged.
      check_Recent ("/c/one.i|/c/two.i|");

      add_Recent ("/c/three.i");
      check_Recent ("/c/three.i|/c/one.i|/c/two.i|");
      check_Written ("/c/three.i" & LF & "/c/one.i" & LF & "/c/two.i" & LF);

      declare
         Many : ada.Strings.unbounded.unbounded_String;
      begin
         for Each in 1 .. max_Recent + 5
         loop
            ada.Strings.unbounded.append (Many, "/d/" & ada.Strings.fixed.trim (Each'Image, ada.Strings.Left) & ".i" & LF);
         end loop;

         swig4ada_GUI.text_File.save (recent_File, ada.Strings.unbounded.to_String (Many));
         assert (Natural (recent_Files.Length) = max_Recent,   "a file of more has" & recent_Files.Length'Image & " recent files ... failed !");
      end;
   end recent_Test;



   overriding
   procedure set_Up (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      make_scratch_Folder;
      ada.environment_Variables.set ("XDG_CONFIG_HOME", scratch_Folder);     -- Else the user's own options would be altered.
   end set_Up;



   overriding
   procedure tear_Down (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      rid_scratch_Folder;
   end tear_Down;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("saved_Options Tests");

      Framework.add_test_Routine (T, recall_Test      'Access, "recall Test");
      Framework.add_test_Routine (T, clear_Test       'Access, "clear Test");
      Framework.add_test_Routine (T, Separators_Test  'Access, "Separators Test");
      Framework.add_test_Routine (T, damaged_File_Test'Access, "damaged File Test");
      Framework.add_test_Routine (T, support_Test     'Access, "support Test");
      Framework.add_test_Routine (T, projects_Test    'Access, "projects Test");
      Framework.add_test_Routine (T, Libraries_Test   'Access, "Libraries Test");
      Framework.add_test_Routine (T, zoom_Test        'Access, "zoom Test");
      Framework.add_test_Routine (T, only_Chosen_Test 'Access, "only Chosen Test");
      Framework.add_test_Routine (T, pretty_Printing_Test'Access, "pretty Printing Test");
      Framework.add_test_Routine (T, recent_Test      'Access, "recent Test");
      Framework.add_test_Routine (T, place_Test       'Access, "place Test");
      Framework.add_test_Routine (T, layout_Test      'Access, "layout Test");
   end initialize;


end swig4ada_GUI_Tests.saved_Options;
