with
     swig4ada_GUI.Filenames;


package swig4ada_GUI.pkg_Config
--
-- Finds the folders of the headers of the libraries which pkg-config knows of, which a
-- compiler does not look in by itself, as /usr/include/glib-2.0.
--
is

   function Folders_of (Name : in String;   Includer : in String) return Filenames.Vector;
   --
   -- Those which a compiler is to be given ('-I') for the header of the Name, as an include in
   -- the Includer names it ('glib.h' in /usr/include/glibmm-2.68/glibmm/ustring.h), as
   -- pkg-config gives them, with those of the packages which a package requires: of a package
   -- one of whose own folders has the Includer, as that of its library (not one of the
   -- system's, which many packages' are, as /usr/include), where they have it, as glibmm-2.68's
   -- have the glib.h of glib-2.0, which it requires, not that of glib 1.2; else of one whose own
   -- folders have it, where all such have it in one folder, as gio-2.0 and glib-2.0 do, and
   -- glib-2.0's have glibconfig.h too, of /usr/lib/glib-2.0/include. Of several, those of the
   -- package with the fewest. None where no package has it, or pkg-config is not found. The
   -- packages are read from their files once, as to ask pkg-config of each of 2,000 takes 2.7 s,
   -- and again where PKG_CONFIG_PATH, or the time of one of the folders of the files, changes,
   -- as where a library is installed.


end swig4ada_GUI.pkg_Config;
