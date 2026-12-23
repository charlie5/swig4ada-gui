with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.pkg_Config,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Environment_Variables,
     ada.Strings.unbounded,

     Interfaces.C;


package body swig4ada_GUI_Tests.pkg_Config
is
   use
        Ahven,
        ada.Characters.latin_1,
        ada.Strings.unbounded;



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



   procedure make_Package (Name : in String;   Lines : in String;   Version : in String := "1.0")
   --
   -- Makes the file of a package in the folder 'pc', of the Lines, with the fields which
   -- pkg-config needs, and an 'includedir' of the folder 'include'.
   --
   is
   begin
      make ("pc/" & Name & ".pc",   "prefix=" & scratch_Folder & LF
                                  & "includedir=${prefix}/include" & LF
                                  & "Name: " & Name & LF & "Description: A test." & LF & "Version: " & Version & LF
                                  & Lines);
   end make_Package;



   function Image (Folders : in swig4ada_GUI.Filenames.Vector) return String
   --
   -- Each from the scratch folder, after a blank.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Folders
      loop
         append (Result, " " & (if swig4ada_GUI.Filenames.is_Within (Each, Folder => scratch_Folder) then Each (Each'First + scratch_Folder'Length + 1 .. Each'Last)
                                                                                                    else Each));
      end loop;

      return to_String (Result);
   end Image;



   function sorted_Image (Names : in swig4ada_GUI.Filenames.Vector) return String
   --
   -- That of the Names in order, as the files of the packages are read in the order of their folder.
   --
   is
      package Sorting is new swig4ada_GUI.Filenames.Vectors.generic_Sorting;

      Sorted : swig4ada_GUI.Filenames.Vector := Names;
   begin
      Sorting.sort (Sorted);
      return Image (Sorted);
   end sorted_Image;



   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   function symlink (Target : in Interfaces.C.char_array;   Name : in Interfaces.C.char_array) return Interfaces.C.int
     with Import, Convention => C, External_Name => "symlink";



   procedure link (Target : in String;   Name : in String)
   --
   -- Makes a link of the Name, in the scratch folder, to the Target, from the folder of the link.
   --
   is
   begin
      assert (Interfaces.C."=" (symlink (Interfaces.C.to_C (Target), Interfaces.C.to_C (full (Name))), 0),
              "the link " & Name & " should be made ... failed !");
   end link;



   procedure unlink (Name : in String)
   --
   -- Deletes the link, as the scratch folder is deleted as a tree, which would follow it.
   --
   is
   begin
      if GNAT.OS_Lib.is_Symbolic_Link (full (Name))
      then
         ada.Directories.delete_File (full (Name));
      end if;
   end unlink;



   procedure Folders_Test
   --
   -- The folders of a header are those of the package of the library of the header which
   -- includes it, with those of the packages which that requires, else those of the package
   -- whose own folders have it.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");


      procedure restore
      is
      begin
         if had_Path
         then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
         else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
         end if;

         unlink ("pc/s4g_py3.pc");
         unlink ("pc/s4g_pyold.pc");
         unlink ("pc/s4g_lua5.1.pc");
         unlink ("pc/s4g_lua5.4.pc");
         unlink ("pc/s4g_tie_a.pc");
         unlink ("pc/s4g_tie_b.pc");
      end restore;


      function Folders_of (Name : in String;   Includer : in String) return String
      is (Image (swig4ada_GUI.pkg_Config.Folders_of (Name, Includer => full (Includer))));

   begin
      make_Package ("s4g_base",   "Cflags: -I${includedir}/base-1 -I${pcfiledir}/../lib/base-1/include     # Its own, and those of its configuration.");
      make_Package ("s4g_old",    "Cflags: -I${includedir}/base-0");
      make_Package ("s4g_app",    "Requires: s4g_base" & LF & "Cflags: -I${includedir}/app-2");
      make_Package ("s4g_big",    "Requires: s4g_base s4g_extra" & LF & "Cflags: -I${includedir}/base-1");
      make_Package ("s4g_extra",  "Cflags: -I${includedir}/extra-1");
      make_Package ("s4g_quoted", "Cflags: -I""${includedir}/my lib"" -DQUOTED");
      make_Package ("s4g_bare",   "Libs: -ls4g_bare");

      make ("include/base-1/s4g_base.h",                "");
      make ("include/base-1/s4g_more.h",                "");
      make ("lib/base-1/include/s4g_baseconfig.h",      "");
      make ("include/base-0/s4g_base.h",                "");
      make ("include/app-2/app/app.h",                  "");
      make ("include/my lib/s4g_quoted.h",              "");

      make_Package ("s4g_py-1",   "Cflags: -I${includedir}/py-1",   Version => "3.13");     -- Where one of several is the default,
      make_Package ("s4g_py-2",   "Cflags: -I${includedir}/py-2",   Version => "3.14");     -- as an alias names it,
      make ("include/py-1/s4g_py.h", "");
      make ("include/py-2/s4g_py.h", "");
      link ("s4g_py-2.pc", "pc/s4g_py3.pc");

      make_Package ("s4g_lua51",  "Cflags: -I${includedir}/lua-1",  Version => "5.9");      -- or that of the latest of several
      make_Package ("s4g_lua54",  "Cflags: -I${includedir}/lua-4",  Version => "5.10");     -- which aliases name, by number,
      make ("include/lua-1/s4g_lua.h", "");
      make ("include/lua-4/s4g_lua.h", "");
      link ("s4g_lua51.pc", "pc/s4g_lua5.1.pc");
      link ("s4g_lua54.pc", "pc/s4g_lua5.4.pc");
      make_Package ("s4g_luax",   "Cflags: -I${includedir}/lua-1",  Version => "9.0");      -- of the aliases alone, not of another which gives
                                                                                          -- the folder, as PyImath does python3.14's,

      make_Package ("s4g_tie-a",  "Cflags: -I${includedir}/tie-a");                         -- but not where two are as late.
      make_Package ("s4g_tie-b",  "Cflags: -I${includedir}/tie-b");
      make ("include/tie-a/s4g_tie.h", "");
      make ("include/tie-b/s4g_tie.h", "");
      link ("s4g_tie-a.pc", "pc/s4g_tie_a.pc");
      link ("s4g_tie-b.pc", "pc/s4g_tie_b.pc");

      make_Package ("s4geig3",    "Cflags: -I${includedir}/eig-3");      -- Of a name with a folder, one named after that folder,
      make_Package ("s4g_copy",   "Cflags: -I${includedir}/copy");       -- rather than another which has a copy,
      make ("include/eig-3/S4geig/Core",  "");
      make ("include/copy/S4geig/Core",   "");
      make_Package ("s4gtk4",     "Cflags: -I${includedir}/tk-4");       -- but not where another is of a name which begins
      make_Package ("s4gtk+-3.0", "Cflags: -I${includedir}/tk-3");       -- alike, but for digits.
      make ("include/tk-4/s4gtk/s4gtk.h", "");
      make ("include/tk-3/s4gtk/s4gtk.h", "");

      make_Package ("s4g-adwq",     "Requires: s4g_adwqdep"  & LF & "Cflags: -I/usr/include");     -- Of a package named after the folder of
      make_Package ("s4g-adwq6",    "Requires: s4g_adwqdep6" & LF & "Cflags: -I/usr/include");     -- the system's which has the includer, as
      make_Package ("s4g_adwqdep",  "Cflags: -I${includedir}/adwq-5");                              -- adwaita-qt is of /usr/include/AdwaitaQt,
      make_Package ("s4g_adwqdep6", "Cflags: -I${includedir}/adwq-6");                              -- with its digits.
      make ("include/adwq-5/s4g_adwqcolor.h", "");
      make ("include/adwq-6/s4g_adwqcolor.h", "");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("pc"));

      check (Folders_of ("s4g_base.h",       "include/app-2/app/app.h"),     " include/app-2 include/base-1 lib/base-1/include");     -- Of the includer's library, with those which it requires.
      check (Folders_of ("s4g_base.h",       "include/base-0/sub/x.h"),      " include/base-0");                                      -- Another version's,
      check (Folders_of ("s4g_base.h",       "elsewhere/user.h"),            "");                                                     -- but not which, where neither is the includer's.
      check (Folders_of ("s4g_baseconfig.h", "elsewhere/user.h"),            " include/base-1 lib/base-1/include");                   -- Of that which has it,
      check (Folders_of ("s4g_more.h",       "elsewhere/user.h"),            " include/base-1 lib/base-1/include");                   -- of the fewest where several do, not of s4g_big,
      check (Folders_of ("s4g_quoted.h",     "elsewhere/user.h"),            " include/my lib");                                      -- with a blank in its name.
      check (Folders_of ("s4g_py.h",         "elsewhere/user.h"),            " include/py-2");                                        -- That which an alias gives,
      check (Folders_of ("s4g_lua.h",        "elsewhere/user.h"),            " include/lua-4");                                       -- that of the latest,
      check (Folders_of ("s4g_tie.h",        "elsewhere/user.h"),            "");                                                     -- but not of two as late.
      check (Folders_of ("S4geig/Core",      "elsewhere/user.h"),            " include/eig-3");
      check (Folders_of ("s4gtk/s4gtk.h",    "elsewhere/user.h"),            "");
      check (Folders_of ("s4g_nowhere.h",    "elsewhere/user.h"),            "");
      check (Folders_of ("s4g_nowhere.h",    "include/app-2/app/app.h"),     "");                                                     -- Nor of the includer's library.
      check (Folders_of ("../base-1/s4g_more.h", "include/base-0/x.h"),      "");                                                     -- One from the includer's folder is none.

      check (Image (swig4ada_GUI.pkg_Config.Folders_of ("s4g_adwqcolor.h", Includer => "/usr/include/S4gAdwq/s4g_adwq.h")),    " include/adwq-5");
      check (Image (swig4ada_GUI.pkg_Config.Folders_of ("s4g_adwqcolor.h", Includer => "/usr/include/S4gAdwq6/s4g_adwq.h")),   " include/adwq-6");
      check (Image (swig4ada_GUI.pkg_Config.Folders_of ("s4g_adwqcolor.h", Includer => "/usr/include/s4g_adwq.h")),            "");     -- Not of the folder itself.

      make_Package ("s4g_late",   "Cflags: -I${includedir}/late-1");     -- They are read again where a package is installed.
      make ("include/late-1/s4g_late.h", "");

      check (Folders_of ("s4g_late.h",       "elsewhere/user.h"),            " include/late-1");

      restore;

      check (Folders_of ("s4g_baseconfig.h", "elsewhere/user.h"),            "");     -- They are read again where the path changes.

   exception
      when others =>
         restore;
         raise;
   end Folders_Test;



   procedure Packages_Test
   --
   -- The packages whose own folders have a header, and those of a name, by its stem, and the
   -- libraries of each, and the packages which it requires only for its own.
   --
   is
      use swig4ada_GUI.pkg_Config;

      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");


      procedure restore
      is
      begin
         if had_Path
         then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
         else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
         end if;
      end restore;

   begin
      make_Package ("s4gzorb",         "Cflags: -I${includedir}/zorb-1" & LF & "Libs: -L${prefix}/lib -ls4gzorb");
      make_Package ("libs4gzorb2",     "Libs: -ls4gzorb2");
      make_Package ("s4gzorb_extra",   "Requires: s4gzorb" & LF & "Cflags: -I${includedir}/zorb-1" & LF & "Libs: -ls4gzorb_extra");
      make_Package ("s4gsys",          "Cflags: -I/usr/include" & LF & "Libs: -ls4gsys");
      make_Package ("s4gprivy",        "Requires.private: s4gzorb >= 0.5, s4gzorb_extra" & LF & "Libs: -ls4gprivy");
      make_Package ("s4gafter",        "Libs: -L${prefix}/lib -ls4gafter -ls4gzorb -ls4gthr");
      make_Package ("s4gfile",         "Libs: -Wl,--start-group ${prefix}/lib/libs4gfile.a -Wl,--end-group -ls4gthr");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("pc"));

      check (sorted_Image (Packages_having (full ("include/zorb-1/zorb/z.h"))),   " s4gzorb s4gzorb_extra");
      check (sorted_Image (Packages_having (full ("include/other/o.h"))),         "");
      check (sorted_Image (Packages_having ("/usr/include/s4g_stdio.h")),         "");     -- Not of a folder of the system's.

      check (stem_Of ("libpng16"),     "png");
      check (stem_Of ("PNG"),          "png");
      check (stem_Of ("libxml-2.0"),   "xml");
      check (stem_Of ("libxml2"),      "xml");
      check (stem_Of ("gtk+-3.0"),     "gtk+");
      check (stem_Of ("FLAC++"),       "flac++");
      check (stem_Of ("zlib"),         "zlib");
      check (stem_Of ("lib"),          "lib");
      check (stem_Of ("2.0"),          "");

      check (sorted_Image (Packages_named ("s4gzorb")),         " libs4gzorb2 s4gzorb");
      check (sorted_Image (Packages_named ("S4GZORB-1.0")),     " libs4gzorb2 s4gzorb");
      check (sorted_Image (Packages_named ("s4gzorb_extra")),   " s4gzorb_extra");
      check (sorted_Image (Packages_named ("2.0")),             "");

      check (sorted_Image (Packages_giving ("s4gzorb")),         " s4gzorb");           -- By the first library of their Libs,
      check (sorted_Image (Packages_giving ("s4gafter")),        " s4gafter");          -- not by those after it,
      check (sorted_Image (Packages_giving ("s4gthr")),          "");                   -- nor by one after a file.
      check (sorted_Image (Packages_giving ("s4gzorb_extra")),   " s4gzorb_extra");     -- nor by those of what they require.
      check (sorted_Image (Packages_giving ("s4gnone")),         "");

      check (Libraries_of ("s4gzorb_extra"),   "-ls4gzorb_extra -L" & full ("lib") & " -ls4gzorb");     -- With those which it requires.
      check (Libraries_of ("s4gnone"),         "");
      check (Libraries_of ("s4gprivy"),        "-ls4gprivy");     -- Not those which it requires only for its own,

      check (Image (private_Requirements ("s4gprivy")),        " s4gzorb s4gzorb_extra");     -- which these tell, without their versions.
      check (Image (private_Requirements ("s4gzorb_extra")),   "");
      check (Image (private_Requirements ("s4gnone")),         "");

      check (Image (Requirements ("s4gzorb_extra")),           " s4gzorb");     -- And those which it requires,
      check (Image (Requirements ("s4gprivy")),                "");             -- not only for its own.
      check (Image (Requirements ("s4gnone")),                 "");

      restore;

   exception
      when others =>
         restore;
         raise;
   end Packages_Test;



   procedure own_Folders_Test
   --
   -- The packages, and the folders which the Cflags of each give, but those of the system,
   -- and those of a package whose file is a link, from the file which it leads to.
   --
   is
      use swig4ada_GUI.pkg_Config;

      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");
      procedure restore
      is
      begin
         if had_Path
         then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
         else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
         end if;

         unlink ("pc/s4glinked.pc");
      end restore;

   begin
      make_Package ("s4gzorb",         "Cflags: -I${includedir}/zorb-1 -I${includedir}/zorb-1/more -DZORB" & LF & "Libs: -ls4gzorb");
      make_Package ("s4gzorb_extra",   "Requires: s4gzorb" & LF & "Cflags: -I${includedir}/zorb-1");
      make_Package ("s4gsys",          "Cflags: -I/usr/include" & LF & "Libs: -ls4gsys");
      make_Package ("s4gbare",         "Libs: -ls4gbare");

      make ("elsewhere/lib/pkgconfig/s4glinked.pc",   "prefix=${pcfiledir}/../.."                                          & LF
                                                    & "Name: s4glinked" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                                    & "Cflags: -I${prefix}/include/linked");
      make ("elsewhere/include/linked/linked.h", "");

      make_Package ("s4gother",        "Cflags: -I${includedir}/other");     -- One which has a header of the same name,
      make ("include/other/linked.h", "");

      link ("../elsewhere/lib/pkgconfig/s4glinked.pc", "pc/s4glinked.pc");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("pc"));

      declare
         All_Of : constant swig4ada_GUI.Filenames.Vector := all_Packages;
      begin
         assert (All_Of.contains ("s4gzorb") and then All_Of.contains ("s4gbare") and then All_Of.contains ("s4glinked"),
                 "all the packages should be known ... failed !");
         assert (not All_Of.contains ("s4gnone"),   "s4gnone should not be known ... failed !");
      end;

      check (Image (own_Folders_of ("s4gzorb")),         " include/zorb-1 include/zorb-1/more");
      check (Image (own_Folders_of ("s4gzorb_extra")),   " include/zorb-1");     -- Not those of what it requires,
      check (Image (own_Folders_of ("s4gsys")),          "");                    -- nor those of the system.
      check (Image (own_Folders_of ("s4gbare")),         "");
      check (Image (own_Folders_of ("s4gnone")),         "");
      check (Image (own_Folders_of ("s4glinked")),       " elsewhere/include/linked");     -- From the folder of the file which the link leads to.

      check (Image (Folders_of ("linked.h", Includer => full ("user.h"))),   "");     -- so that it is not known which, as a link to a file
                                                                                       -- of its own name is no alias, which would name the
                                                                                       -- default.

      declare
         Packaged : constant swig4ada_GUI.Filenames.Vector := packaged_Folders;
      begin
         assert (Packaged.contains (full ("include/zorb-1")) and then Packaged.contains (full ("elsewhere/include/linked")),
                 "the folders of the packages should be known ... failed !");
      end;

      restore;

   exception
      when others =>
         restore;
         raise;
   end own_Folders_Test;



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
      T.set_Name ("pkg_Config Tests");

      Framework.add_test_Routine (T, Folders_Test'Access,     "Folders Test");
      Framework.add_test_Routine (T, Packages_Test'Access,    "Packages Test");
      Framework.add_test_Routine (T, own_Folders_Test'Access, "own Folders Test");
   end initialize;


end swig4ada_GUI_Tests.pkg_Config;
