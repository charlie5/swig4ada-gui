with
     swig4ada_GUI.Filenames;


package body swig4ada_GUI_Tests.Filenames
is
   use
        Ahven,
        swig4ada_GUI.Filenames;



   procedure is_Within_Test
   is
      procedure check_Within (Filename : in String;   Folder : in String;   Expected : in Boolean)
      is
      begin
         assert (is_Within (Filename, Folder) = Expected,   "'" & Filename & "' within '" & Folder & "' ... failed !");
      end check_Within;

   begin
      check_Within ("/a/b/c.i",  "/a/b",   True);
      check_Within ("/a/b/c.i",  "/a",     True);      -- At any depth.
      check_Within ("/a/bc/d.i", "/a/b",   False);     -- Not a folder which but begins alike,
      check_Within ("/a/b",      "/a/b",   False);     -- nor the folder itself,
      check_Within ("/a/b/",     "/a/b",   False);
      check_Within ("/a/c.i",    "/a/b",   False);     -- nor another.
   end is_Within_Test;



   procedure from_Home_Test
   is
      procedure check_Home (Filename : in String;   Home : in String;   Expected : in String)
      is
         Found : constant String := from_Home (Filename, Home);
      begin
         assert (Found = Expected,   "'" & Filename & "' from '" & Home & "' is '" & Found & "' ... failed !");
      end check_Home;

   begin
      check_Home ("/home/ann/geo/geo.i",    "/home/ann",    "~/geo/geo.i");
      check_Home ("/home/ann/geo/geo.i",    "/home/ann/",   "~/geo/geo.i");            -- A Home which ends with a '/'.
      check_Home ("/home/anne/geo.i",       "/home/ann",    "/home/anne/geo.i");       -- Another which but begins alike.
      check_Home ("/opt/geo.i",             "/home/ann",    "/opt/geo.i");
      check_Home ("/home/ann",              "/home/ann",    "/home/ann");              -- The Home itself.
      check_Home ("/geo.i",                 "/",            "/geo.i");                 -- A Home of the root,
      check_Home ("/geo.i",                 "",             "/geo.i");                 -- or none, is not used.
      check_Home (String'("/home/ann/x.i") (6 .. 13), "/ann", "~/x.i");               -- Of a slice.
   end from_Home_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Filenames Tests");

      Framework.add_test_Routine (T, is_Within_Test'Access, "is_Within Test");
      Framework.add_test_Routine (T, from_Home_Test'Access, "from_Home Test");
   end initialize;


end swig4ada_GUI_Tests.Filenames;
