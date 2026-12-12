with
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables;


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
      Framework.add_test_Routine (T, Libraries_Test   'Access, "Libraries Test");
      Framework.add_test_Routine (T, zoom_Test        'Access, "zoom Test");
   end initialize;


end swig4ada_GUI_Tests.saved_Options;
