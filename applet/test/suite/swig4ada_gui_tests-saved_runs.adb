with
     swig4ada_GUI.Bound,
     swig4ada_GUI.Message,
     swig4ada_GUI.saved_Runs,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables;


package body swig4ada_GUI_Tests.saved_Runs
is
   use
        Ahven,
        swig4ada_GUI,
        swig4ada_GUI.saved_Runs,

        ada.Characters.latin_1;

   use type
       Bound.Set,
       Message.Tally;


   Messages : constant String :=   "Binding function: 'f'"                                      & LF     -- Progress, which is passed over.
                                 & "foo.h:3: Warning 861: Unable to bind the function 'f'."     & LF
                                 & "foo.h:9: Warning 861: Unable to bind the function 'f'."     & LF     -- The same, but for its line.
                                 & "foo.h:12: Warning 862: The layout of 'S' may not match."    & LF;

   Spec     : constant String :=   "package foo_c.Binding is"                                   & LF
                                 & "   procedure f;"                                            & LF
                                 & "   procedure f (x : in Integer);"                           & LF     -- An overload.
                                 & "   function  g return Integer;"                             & LF
                                 & "end foo_c.Binding;"                                         & LF;

   the_Tally : constant Message.Tally := Message.Tally_of     (Messages);
   the_Set   : constant Bound.Set     := Bound.Subprograms_in (Spec);



   function runs_Folder return String
   is
   begin
      return scratch_Folder & "/swig4ada_gui/runs";
   end runs_Folder;



   procedure recall_Test
   is
   begin
      assert (Warnings    ("/a/foo.i") = Message.no_Tally,   "warnings are remembered before any are kept ... failed !");
      assert (Subprograms ("/a/foo.i") = Bound.no_Set,       "subprograms are remembered before any are kept ... failed !");

      Warnings_are    (the_Tally, for_File => "/a/foo.i");
      Subprograms_are (the_Set,   for_File => "/a/foo.i");

      assert (Warnings    ("/a/foo.i") = the_Tally,          "the warnings are not those kept ... failed !");
      assert (Subprograms ("/a/foo.i") = the_Set,            "the subprograms are not those kept ... failed !");
      assert (Warnings    ("/a/bar.i") = Message.no_Tally,   "the warnings of another file are remembered ... failed !");
      assert (Subprograms ("/a/bar.i") = Bound.no_Set,       "the subprograms of another file are remembered ... failed !");

      declare
         the_Comparison : constant Message.Comparison := Message.compared (Messages, Before => Warnings ("/a/foo.i"));
      begin
         assert (the_Comparison.is_Compared,                 "the run is not compared ... failed !");
         assert (the_Comparison.Gone = 0,                    "warnings are gone ... failed !");
         assert (the_Comparison.Fresh.is_Empty,              "warnings are new ... failed !");
      end;

      assert (Bound.Note (Bound.compared (the_Set, Before => Subprograms ("/a/foo.i"))) = "3 subprograms, the same as the run before",
              "the subprograms are '" & Bound.Note (Bound.compared (the_Set, Before => Subprograms ("/a/foo.i"))) & "' ... failed !");

      assert (ada.Directories.exists (runs_Folder),   "they are not kept in the cache folder ... failed !");

      Warnings_are (the_Tally, for_File => "1" & HT & "odd.i");     -- A name which is not taken for a count.
      assert (Warnings ("1" & HT & "odd.i") = the_Tally,   "the warnings of '1<tab>odd.i' are not those kept ... failed !");
   end recall_Test;



   procedure none_Test
   --
   -- A run of no warnings, or of specs with no subprograms, is kept, as against none.
   --
   is
      no_Warnings    : constant Message.Tally := Message.Tally_of ("Binding function: 'f'" & LF);
      no_Subprograms : constant Bound.Set     := Bound.Subprograms_in ("package foo_c is" & LF & "end foo_c;" & LF);
   begin
      Warnings_are    (no_Warnings,    for_File => "/a/foo.i");
      Subprograms_are (no_Subprograms, for_File => "/a/foo.i");

      assert (Warnings    ("/a/foo.i") = no_Warnings,        "no warnings are not kept ... failed !");
      assert (Subprograms ("/a/foo.i") = no_Subprograms,     "no subprograms are not kept ... failed !");
      assert (Warnings    ("/a/foo.i") /= Message.no_Tally,  "no warnings are taken for no run ... failed !");
      assert (Subprograms ("/a/foo.i") /= Bound.no_Set,      "no subprograms are taken for no run ... failed !");

      assert (Natural (Message.compared (Messages, Before => Warnings ("/a/foo.i")).Fresh.Length) = 3,
              "the warnings are not all new ... failed !");
   end none_Test;



   procedure replace_Test
   is
      Other : constant Message.Tally := Message.Tally_of ("foo.h:12: Warning 862: The layout of 'S' may not match." & LF);
   begin
      Warnings_are (the_Tally, for_File => "/a/foo.i");
      Warnings_are (Other,     for_File => "/a/foo.i");

      assert (Warnings ("/a/foo.i") = Other,   "the warnings are not those kept last ... failed !");
   end replace_Test;



   procedure forget_Test
   is
   begin
      Warnings_are    (Message.no_Tally, for_File => "/a/foo.i");     -- Of what is not kept.
      Subprograms_are (Bound.no_Set,     for_File => "/a/foo.i");

      Warnings_are    (the_Tally,        for_File => "/a/foo.i");
      Subprograms_are (the_Set,          for_File => "/a/foo.i");
      Warnings_are    (Message.no_Tally, for_File => "/a/foo.i");
      Subprograms_are (Bound.no_Set,     for_File => "/a/foo.i");

      assert (Warnings    ("/a/foo.i") = Message.no_Tally,   "the warnings are not forgotten ... failed !");
      assert (Subprograms ("/a/foo.i") = Bound.no_Set,       "the subprograms are not forgotten ... failed !");
   end forget_Test;



   procedure other_Name_Test
   --
   -- A file of the same hash as another is not taken for it.
   --
   is
      use ada.Directories;

      the_Search : Search_Type;
      the_Entry  : Directory_Entry_Type;
   begin
      Warnings_are (the_Tally, for_File => "/a/foo.i");

      start_Search (the_Search, runs_Folder, Pattern => "*.warnings");
      get_next_Entry (the_Search, the_Entry);
      end_Search (the_Search);

      declare
         Name : constant String := full_Name (the_Entry);
         Text : constant String := text_File.load (Name);
      begin
         assert (Text (Text'First .. Text'First + 8) = "/a/foo.i" & LF,   "the file does not begin with its name ... failed !");

         text_File.save (Name, "/a/other.i" & Text (Text'First + 8 .. Text'Last));
      end;

      assert (Warnings ("/a/foo.i") = Message.no_Tally,   "the warnings of another file are taken ... failed !");
   end other_Name_Test;



   overriding
   procedure set_Up (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      make_scratch_Folder;
      ada.environment_Variables.set ("XDG_CACHE_HOME", scratch_Folder);     -- Else the user's own runs would be altered.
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
      T.set_Name ("saved_Runs Tests");

      Framework.add_test_Routine (T, recall_Test    'Access, "recall Test");
      Framework.add_test_Routine (T, none_Test      'Access, "none Test");
      Framework.add_test_Routine (T, replace_Test   'Access, "replace Test");
      Framework.add_test_Routine (T, forget_Test    'Access, "forget Test");
      Framework.add_test_Routine (T, other_Name_Test'Access, "other Name Test");
   end initialize;


end swig4ada_GUI_Tests.saved_Runs;
