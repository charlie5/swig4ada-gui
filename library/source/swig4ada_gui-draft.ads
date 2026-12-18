with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Module,

     ada.Strings.unbounded;


package swig4ada_GUI.Draft
--
-- Drafts the interface file of a library from its headers, for the user to carry on from.
--
is
   nothing_to_Bind : exception;


   type Item is
      record
         Name      : ada.Strings.unbounded.unbounded_String;     -- Of the library, such as 'foo'. Its module is 'foo_c'.
         Text      : ada.Strings.unbounded.unbounded_String;     -- The interface file.
         Options   : ada.Strings.unbounded.unbounded_String;     -- What swig4ada must be given with it.
         Libraries : ada.Strings.unbounded.unbounded_String;     -- Those to link the binding with ('-lxml2'), else "".
      end record;

   function to_Draft (Headers     : in Filenames.Vector;
                      Modules     : in Module.Vector := [];
                      Named       : in String        := "";
                      only_Chosen : in Boolean       := False) return Item;
   --
   -- The other headers of the library which these include are put in too, and all are in the
   -- order which swig4ada needs them, each after those whose types it uses. Where one is
   -- needed but for its simple types and macros, and defines no structure nor enumeration
   -- with a name, it is by an '%import', which binds its types but not its functions, with a
   -- comment of what an '%include' would bind (Declaration.Summary); where only_Chosen, each
   -- which was not chosen is, so that the draft binds the functions of the chosen alone, and
   -- of those which a chosen header but gathers together (gtk.h's). One which is included
   -- only on some condition is put in as a comment.
   --
   -- The Modules are imported, and the headers which they have are left out.
   --
   -- The library is Named, else after the folder of the headers, where they are of one, else
   -- after the first.
   --
   -- Raises 'nothing_to_Bind' when there are no headers but those which the Modules bind, and
   -- the exceptions of ada.IO_Exceptions when a header can not be read.


   function package_Draft (Package_Name : in String;
                           Headers      : in Filenames.Vector;
                           Modules      : in Module.Vector := [];
                           only_Chosen  : in Boolean       := False) return Item;
   --
   -- Of the Headers of the package of pkg-config (package_Headers), named after it less its
   -- version ('libxml' of libxml-2.0), and to be linked with the Libraries which to_Draft
   -- finds, else with those of the package. Raises 'nothing_to_Bind' where there are none.
   -- The Headers are those chosen, for only_Chosen.


   function package_Headers (Package_Name : in String;
                             Named_In     : in Filenames.Vector := Filenames.system_Folders) return Filenames.Vector;
   --
   -- The headers of the package which none of its others includes, as a draft follows the
   -- includes of those which it has, in order: of its own folders, and those below them
   -- (pkg_Config.own_Folders_of: /usr/include/libxml2 of libxml-2.0), but the own folders of
   -- other packages (Qt6Gui's /usr/include/qt6/QtGui, below Qt6Core's /usr/include/qt6) and
   -- those named 'private', and but the headers of one of them which has another (Qt6Widgets'
   -- /usr/include/qt6, which has its /usr/include/qt6/QtWidgets); else, where it has none, as
   -- it is in a folder of the system's, the headers_Named after it there, in those Named_In.
   -- An include counts in any part of its header, as curl.h's of typecheck-gcc.h is only for
   -- gcc, from the folder of its header, those above it, and those folders. Of those which
   -- include each other and none of the rest, that which leads to the most of them. Where the
   -- package's own libraries (those which it gives, less those of the packages which it
   -- requires: libSDL2_image, not libSDL2) export anything, one which they do not serve is
   -- left out, and its includes do not count, so that those which only it includes are judged
   -- in its place, as a folder may have the headers of several libraries: all SDL2's give
   -- /usr/include/SDL2, which has SDL_image.h, whose functions are libSDL2_image's, and
   -- SDL_opengl.h, whose are libGL's. One is served where they export as many names which it
   -- has outside comments as half at least of the functions and variables which it declares,
   -- as swig4ada sees them, and of those which a macro declares ('PNG_EXPORT (...)'), as a
   -- macro may rename one (gmp's mpz_add, which libgmp exports as __gmpz_add), or a member of
   -- a class of it or a name in a namespace ('QBuffer::open'), or one less its outer scopes,
   -- as where a macro opens the namespace ('QName::getPrefix' of xerces's
   -- 'xercesc_3_3::QName::getPrefix', OpenEXR's 'Imf_3_5'); one which declares neither
   -- (gtkx.h, which but includes others, and lzma.h) is kept where it includes more than one
   -- of the package's headers, most of which are kept. Those which a header found by name
   -- includes by a quoted name, from its own folder or one below it, are found too, so that
   -- it may be judged by them (z3.h by z3_api.h). None where none is served, nor of a package
   -- which pkg-config does not know.


   function headers_Named (Name : in String;   Folders : in Filenames.Vector) return Filenames.Vector;
   --
   -- Those of the Folders, to three down, whose name is the Name, less any 'lib' ahead, any
   -- version after a '-', any other '-' or '_', and case ('zlib.h' of zlib,
   -- 'X11/extensions/Xpresent.h' of xpresent, 'xcb/xcb_icccm.h' of xcb-icccm), with those of
   -- a folder of the name, to two down ('curl/*.h' of libcurl, 'X11/*.h' of x11,
   -- 'X11/Xcursor/*.h' of xcursor), but not those of its folders, which are another
   -- library's, as 'X11/extensions/*.h' are; of those, the nearest the top, as one deeper is
   -- another library's, as botan's 'botan/zlib.h' and syslog-ng's 'syslog-ng/compat/curl.h',
   -- in order. Where a depth has none of the name, those below a folder of the name which has
   -- none of its own are taken ('xercesc/*/*.hpp' of xerces-c), but not where another is of
   -- the name, as 'openssl-1.1/openssl/*.h' are of another version; else those whose name
   -- begins with it ('jpeglib.h' of libjpeg), else those whose name, of four letters at
   -- least, begins it ('json/*.h' of jsoncpp).


end swig4ada_GUI.Draft;
