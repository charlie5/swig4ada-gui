with
     swig4ada_GUI.Filenames;


package swig4ada_GUI.pkg_Config
--
-- Finds the folders of the headers of the libraries which pkg-config knows of, which a
-- compiler does not look in by itself, as /usr/include/glib-2.0, and their libraries.
--
is

   function Folders_of (Name : in String;   Includer : in String) return Filenames.Vector;
   --
   -- Those which a compiler is to be given ('-I') for the header of the Name, as an include in
   -- the Includer names it ('glib.h' in /usr/include/glibmm-2.68/glibmm/ustring.h), as
   -- pkg-config gives them, with those of the packages which a package requires: of a package
   -- one of whose own folders has the Includer, as that of its library (not one of the
   -- system's, which many packages' are, as /usr/include), where they have it, as glibmm-2.68's
   -- have the glib.h of glib-2.0, which it requires, not that of glib 1.2; else of a package
   -- named after the first folder below one of the system's which has the Includer, whose own
   -- folders are but the system's, where they have it, as adwaita-qt, of
   -- /usr/include/AdwaitaQt, requires Qt5Widgets, which requires Qt5Gui, whose folder has the
   -- <QColor> of its adwaita.h, as Qt6Gui's has too; else of one whose own folders have it,
   -- where all such have it in one folder, as gio-2.0 and glib-2.0 do, and glib-2.0's have
   -- glibconfig.h too, of /usr/lib/glib-2.0/include; or where one of the folders is given by a
   -- package whose file is a link to another's, as pkg-config names the default of several
   -- versions (python3.pc is a link to python-3.14.pc, whose folder has a Python.h, as
   -- python-3.13's does), of a later version than those of any others so given (python2.pc is a
   -- link to python-2.7.pc, whose folder has one too); or, of a Name with a folder, where one
   -- of the folders is given by a package named after that folder, and none by another of a
   -- name which begins alike, but for digits (eigen3's /usr/include/eigen3 of 'Eigen/Core',
   -- rather than TensorFlow's copy of it; not gtk4's 'gtk/gtk.h', as gtk+-3.0's has it too). Of
   -- several, those of the package with the fewest. None where no package has it, or pkg-config
   -- is not found. The packages are read from their files once, as to ask pkg-config of each of
   -- 2,000 takes 2.7 s, and again where PKG_CONFIG_PATH, or the time of one of the folders of
   -- the files, changes, as where a library is installed.


   function Package_needed (Name : in String;   Needed : in Filenames.Vector) return String;
   --
   -- Of the packages one of whose own folders has the header of the Name, that whose own
   -- library (that which its Libs name first) is one of the Needed, the names of shared
   -- libraries as a library names those which it needs ('libQt5Core.so.5', of
   -- libKF5FileMetaData.so): of several which have it, as Qt5Core's /usr/include/qt/QtCore and
   -- Qt6Core's /usr/include/qt6/QtCore have <QObject>, that whose library the library of the
   -- header which includes it needs, as KDE's libraries give no package of their own, which
   -- would require one. Of several, that whose folders are the fewest (Folders_given); "" where
   -- none is so.


   function Folders_given (Package_Name : in String) return Filenames.Vector;
   --
   -- Those which a compiler is to be given for the headers of the package, as Folders_of gives
   -- them: its own, with those of the packages which it requires; none where pkg-config can
   -- not tell them.


   function is_Packaged (Name : in String) return Boolean;
   --
   -- Whether one of the own folders of a package has the header of the Name.


   function Packages_having (Filename : in String) return Filenames.Vector;
   --
   -- Those one of whose own folders has the header, as libxml-2.0's /usr/include/libxml2 has
   -- libxml/parser.h, but for one of the system's, which many packages' are, as /usr/include,
   -- or one which has such, as guile-3.0's /usr.


   function all_Packages return Filenames.Vector;
   --
   -- The names of those which pkg-config knows of, in order.


   function own_Folders_of (Package_Name : in String) return Filenames.Vector;
   --
   -- Those which the package's own Cflags give ('-I'), as /usr/include/libxml2 of libxml-2.0,
   -- but those of the system and those which have one (Packages_having), in order; none of a
   -- package which pkg-config does not know.


   function packaged_Folders return Filenames.Vector;
   --
   -- The own folders of all the packages, alike, in order.


   function packaged_Libraries return Filenames.Vector;
   --
   -- The folders which the Libs of the packages give ('-L'), each once, in the order of the
   -- packages read: /opt/cuda/lib of cudart.


   function stem_Of (Name : in String) return String;
   --
   -- The Name less case, any 'lib' ahead, and any version after it: 'png' of 'libpng16' and of
   -- 'PNG', 'xml' of 'libxml-2.0' and of 'libxml2', 'gtk+' of 'gtk+-3.0'.


   function Packages_giving (Library : in String) return Filenames.Vector;
   --
   -- Those whose Libs name the Library first ('-lX'), as their own, as adwaita-qt6's name
   -- '-ladwaitaqt6'; not those which name it after their own, as many do '-lpthread' or '-lz'.


   function Packages_named (Name : in String) return Filenames.Vector;
   --
   -- Those whose name has the stem of the Name (stem_Of): 'libpng' and 'libpng16' of 'png',
   -- 'libxml-2.0' of 'libxml2', 'flac++' of 'FLAC++'.


   function Libraries_of (Package_Name : in String) return String;
   --
   -- Those which pkg-config gives to link with the package, with those of the packages which it
   -- requires ('--libs'), as '-lFLAC++ -lFLAC', once; "" where it can not.


   function Requirements (Package_Name : in String) return Filenames.Vector;
   --
   -- The packages which the package requires ('Requires'), whose libraries Libraries_of gives
   -- with its own: sdl2 of SDL2_image; once, and none where pkg-config can not tell them.


   function private_Requirements (Package_Name : in String) return Filenames.Vector;
   --
   -- The packages which the package requires only for its own library ('Requires.private'),
   -- whose libraries Libraries_of does not give, though its headers may include theirs: x11,
   -- xext, xfixes and xrandr of xpresent; once, and none where pkg-config can not tell them.


end swig4ada_GUI.pkg_Config;
