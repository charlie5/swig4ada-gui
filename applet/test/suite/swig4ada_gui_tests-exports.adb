with
     swig4ada_GUI.Exports,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Strings.fixed,
     ada.Strings.Unbounded;


package body swig4ada_GUI_Tests.Exports
is
   use
        Ahven,
        ada.Characters.latin_1;



   function full (Name : in String) return String
   is (scratch_Folder & '/' & Name);



   procedure make (Name : in String;   Text : in String)
   --
   -- Makes a file in the scratch folder.
   --
   is
      use ada.Directories;
   begin
      create_Path (containing_Directory (full (Name)));
      swig4ada_GUI.text_File.save (full (Name), Text & LF);
   end make;



   procedure build (Library : in String;   Source : in String;   Text : in String)
   --
   -- Makes the shared Library of the Source, of the Text, in the scratch folder, by gcc, or by
   -- g++ where it is of C++ ('.cpp').
   --
   is
      use GNAT.OS_Lib;

      is_CPP    : constant Boolean := ada.Strings.fixed.Tail (Source, 4) = ".cpp";
      Program   : String_Access    := Locate_Exec_On_Path (if is_CPP then "g++" else "gcc");
      Arguments : Argument_List    := [new String'("-shared"), new String'("-fPIC"), new String'("-o"), new String'(full (Library)),
                                       new String'(full (Source))];
      Success   : Boolean          := False;
   begin
      make (Source, Text);
      ada.Directories.create_Path (ada.Directories.containing_Directory (full (Library)));

      if Program /= null
      then
         Spawn (Program.all, Arguments, Success);
      end if;

      free (Program);

      for Each of Arguments
      loop
         free (Each);
      end loop;

      assert (Success,   "the compiler should make " & Library & " ... failed !");
   end build;


   procedure archive (Library : in String;   Source : in String;   Text : in String)
   --
   -- Makes the static Library of the Source, of the Text, in the scratch folder, by gcc, or by
   -- g++ where it is of C++ ('.cpp'), and ar.
   --
   is
      use GNAT.OS_Lib;

      is_CPP  : constant Boolean := ada.Strings.fixed.Tail (Source, 4) = ".cpp";
      Object  : constant String  := full (Source) & ".o";
      Success : Boolean          := False;


      procedure run (Name : in String;   Arguments : in out Argument_List)
      is
         Program : String_Access := Locate_Exec_On_Path (Name);
      begin
         Success := False;

         if Program /= null
         then
            Spawn (Program.all, Arguments, Success);
         end if;

         free (Program);

         for Each of Arguments
         loop
            free (Each);
         end loop;
      end run;

   begin
      make (Source, Text);
      ada.Directories.create_Path (ada.Directories.containing_Directory (full (Library)));

      declare
         Arguments : Argument_List := [new String'("-c"), new String'("-fPIC"), new String'("-o"), new String'(Object),
                                       new String'(full (Source))];
      begin
         run ((if is_CPP then "g++" else "gcc"), Arguments);
      end;

      if Success
      then
         declare
            Arguments : Argument_List := [new String'("rcs"), new String'(full (Library)), new String'(Object)];
         begin
            run ("ar", Arguments);
         end;
      end if;

      assert (Success,   "the compiler and ar should make " & Library & " ... failed !");
   end archive;



   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure check (Actual : in Natural;   Expected : in Natural)
   is
   begin
      assert (Actual = Expected,   Actual'Image & " should be" & Expected'Image & " ... failed !");
   end check;



   procedure Names_Test
   --
   -- The name of a symbol of C is the symbol, and that of one of C++ is as far as its mangling
   -- tells it plainly.
   --
   is
      use swig4ada_GUI.Exports;
   begin
      check (plain_Name ("deflate"),                                                    "deflate");
      check (plain_Name ("_Z3fooi"),                                                    "foo");                           -- Of no scope,
      check (plain_Name ("_ZN7leveldb2DB4OpenERKNS_7OptionsERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEEPPS0_"),
                                                                                        "leveldb::DB::Open");             -- of a class,
      check (plain_Name ("_ZNK7leveldb5Slice8ToStringB5cxx11Ev"),                       "leveldb::Slice::ToString");      -- a 'const' one, of an ABI tag,
      check (plain_Name ("_ZN7leveldb2DBC2Ev"),                                         "leveldb::DB");                   -- a constructor,
      check (plain_Name ("_ZN3geo3BoxIiE4areaEv"),                                      "geo::Box");                      -- and as far as a template.
      check (plain_Name ("_ZTV7leveldb"),                                               "");                              -- Not a vtable,
      check (plain_Name ("_ZNSt6vectorIiSaIiEE9push_backEOi"),                          "");                              -- nor a name of std,
      check (plain_Name ("_ZN99short"),                                                 "");                              -- nor one which is not whole.
      check (plain_Name ("_Z"),                                                         "_Z");
      check (plain_Name (""),                                                           "");
   end Names_Test;



   function Count (Names : in swig4ada_GUI.Header.Name_Set;   Library : in String) return Natural
   is (Natural (swig4ada_GUI.Exports.Exported (Names, Library => full (Library)).Length));



   procedure Exported_Test
   --
   -- Those which a library defines and exports, of C and of C++, and those of one which a
   -- script of the linker names, of the names given, and all of them.
   --
   is
      use swig4ada_GUI.Exports;

      C_Names   : swig4ada_GUI.Header.Name_Set;
      CPP_Names : swig4ada_GUI.Header.Name_Set;


      function Image (Names : in swig4ada_GUI.Header.Name_Set) return String
      is
         Result : ada.Strings.Unbounded.unbounded_String;
      begin
         for Each of Names
         loop
            ada.Strings.Unbounded.append (Result, " " & Each);
         end loop;

         return ada.Strings.Unbounded.to_String (Result);
      end Image;

   begin
      build ("lib/libx.so",   "src/x.c",   "int x_open (void) { return 1; }"                                         & LF
                                         & "int x_count = 2;"                                                        & LF
                                         & "static int x_hidden (void) { return 3; }"                                & LF     -- Not one which is static,
                                         & "__attribute__ ((visibility (""hidden""))) int x_inner (void) { return 4; }" & LF  -- nor hidden,
                                         & "extern int x_used (void);"                                               & LF     -- nor one which it uses.
                                         & "int x_call (void) { return x_used () + x_hidden () + x_inner (); }");

      build ("lib/libgeo.so", "src/geo.cpp",   "namespace geo"                                                       & LF
                                             & "{"                                                                   & LF
                                             & "   struct Circle { Circle (); double area () const; static int made; };" & LF
                                             & "   Circle::Circle () {}"                                             & LF
                                             & "   double Circle::area () const { return 1.0; }"                     & LF
                                             & "   int Circle::made = 0;"                                            & LF
                                             & "   double scale (double x) { return x; }"                            & LF
                                             & "}");

      C_Names   := ["x_open", "x_count", "x_hidden", "x_inner", "x_used", "x_call", "x_missing"];
      CPP_Names := ["geo::Circle", "geo::Circle::area", "geo::Circle::made", "geo::scale", "geo::Square", "scale"];

      check (Count (C_Names,   "lib/libx.so"),         3);
      check (Count (CPP_Names, "lib/libgeo.so"),       4);

      check (Image (Exported (C_Names,   Library => full ("lib/libx.so"))),     " x_call x_count x_open");
      check (Image (Exported (CPP_Names, Library => full ("lib/libgeo.so"))),   " geo::Circle geo::Circle::area geo::Circle::made geo::scale");

      check (Image (Names_of (full ("lib/libx.so"))),                         " x_call x_count x_open");     -- All of them.
      check (Image (Names_of (full ("lib/libgeo.so"))),                       " geo::Circle geo::Circle::area geo::Circle::made geo::scale");

      make ("lib/libscript.so",   "/* GNU ld script */" & LF & "GROUP ( " & full ("lib/libx.so") & " AS_NEEDED ( " & full ("lib/libgeo.so") & " ) )");

      check (Count (C_Names,   "lib/libscript.so"),    3);     -- That which a script names.
      check (Count (CPP_Names, "lib/libscript.so"),    4);

      make ("lib/libloop.so",   "GROUP ( " & full ("lib/libloop.so") & " )");     -- One which names itself is read once.

      check (Image (Names_of (full ("lib/libscript.so"))),                    " geo::Circle geo::Circle::area geo::Circle::made geo::scale x_call x_count x_open");

      check (Count (C_Names,   "lib/libloop.so"),      0);
      check (Count (C_Names,   "src/x.c"),             0);     -- None of what is no library,
      check (Count (C_Names,   "lib/libnone.so"),      0);     -- nor of what is not there.
      check (Image (Names_of (full ("lib/libnone.so"))),                      "");
   end Exported_Test;



   procedure Needed_Test
   --
   -- The libraries which a shared library needs, as its dynamic section names them.
   --
   is
      use swig4ada_GUI;

      function has (Needs : in Filenames.Vector;   Library : in String) return Boolean
      is (for some Each of Needs => Each = Library);

   begin
      build ("nd/libx.so",   "src/nx.c",     "int x_open (void) { return 1; }");
      build ("nd/libgeo.so", "src/ngeo.cpp", "namespace geo { int scale (int s) { return 2 * s; } }");
      make  ("nd/libscript.so", "GROUP ( " & full ("nd/libx.so") & " )");

      assert (has (swig4ada_GUI.Exports.Needed (full ("nd/libx.so")),   "libc.so.6"),          "a library of C needs the C library ... failed !");
      assert (has (swig4ada_GUI.Exports.Needed (full ("nd/libgeo.so")), "libstdc++.so.6"),     "one of C++ that of C++ ... failed !");
      assert (swig4ada_GUI.Exports.Needed (full ("nd/libscript.so")).is_Empty,                 "a script of the linker needs none ... failed !");
      assert (swig4ada_GUI.Exports.Needed (full ("nd/libnone.so")).is_Empty,                   "nor what is not there ... failed !");
   end Needed_Test;



   procedure Archived_Test
   --
   -- Those which a static library defines, by its index of symbols, of C and of C++, and the
   -- static libraries of folders which define any of some names.
   --
   is
      use swig4ada_GUI.Exports;

      function Image (Names : in swig4ada_GUI.Header.Name_Set) return String
      is
         Result : ada.Strings.Unbounded.unbounded_String;
      begin
         for Each of Names
         loop
            ada.Strings.Unbounded.append (Result, " " & Each);
         end loop;

         return ada.Strings.Unbounded.to_String (Result);
      end Image;


      function Image (Counts : in Count_Maps.Map) return String
      is
         Result : ada.Strings.Unbounded.unbounded_String;
      begin
         for Each in Counts.Iterate
         loop
            ada.Strings.Unbounded.append (Result, " " & ada.Directories.simple_Name (Count_Maps.Key (Each)) & Count_Maps.Element (Each)'Image);
         end loop;

         return ada.Strings.Unbounded.to_String (Result);
      end Image;

   begin
      archive ("st/libst.a",    "src/st.c",     "int st_open (void) { return 1; }"                 & LF
                                              & "int st_count = 2;"                                & LF
                                              & "static int st_hidden (void) { return 3; }"        & LF     -- Not one which is static,
                                              & "extern int st_used (void);"                       & LF     -- nor one which it uses.
                                              & "int st_call (void) { return st_used () + st_hidden (); }");
      archive ("st/libgst.a",   "src/gst.cpp",  "namespace geo { double scale (double x) { return x; } }");
      archive ("st/libboth.a",  "src/both.c",   "int both_open (void) { return 1; }");
      build   ("st/libboth.so", "src/both2.c",  "int both_close (void) { return 1; }");     -- Which '-l' takes in place of libboth.a.
      make    ("st/libbad.a",   "!<arch>" & LF & "no index");

      check (Image (archived_Names (full ("st/libst.a"))),    " st_call st_count st_open");
      check (Image (archived_Names (full ("st/libgst.a"))),   " geo::scale");
      check (Image (archived_Names (full ("st/libbad.a"))),   "");     -- Not of what has no index,
      check (Image (archived_Names (full ("st/gone.a"))),     "");     -- nor of what is not there.

      check (Image (Archivers (["st_open", "st_call", "geo::scale", "both_open", "gone"], [full ("st"), full ("st/../st")])),
             " libgst.a 1 libst.a 2");     -- Not libboth.a, and each folder once.
      check (Image (Archivers (["st_open"], [full ("st/none")])),   "");
   end Archived_Test;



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



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Exports Tests");

      Framework.add_test_Routine (T, Names_Test'Access, "Names Test");
      Framework.add_test_Routine (T, Exported_Test'Access, "Exported Test");
      Framework.add_test_Routine (T, Archived_Test'Access, "Archived Test");
      Framework.add_test_Routine (T, Needed_Test'Access, "Needed Test");
   end initialize;


end swig4ada_GUI_Tests.Exports;
