with
     ada.Containers.indefinite_Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Filenames
--
-- Provides for the names of files and folders.
--
is
   package Vectors is new ada.Containers.indefinite_Vectors (Positive, String);
   subtype Vector  is     Vectors.Vector;

   procedure add (Name : in String;   To : in out Vector);
   --
   -- Does nothing when the Name is there already.


   function absolute    (Filename : in String;   Folder : in String := "") return String;
   --
   -- Taken from the Folder, else from the current one. A link is not followed, unlike by
   -- 'ada.Directories.full_Name', so that a binding is written beside the link to its
   -- interface file, as when swig4ada is run by hand.

   function is_Within   (Filename : in String;   Folder : in String) return Boolean;
   --
   -- Both are absolute names.

   function from_Home   (Filename : in String;   Home : in String) return String;
   --
   -- The Filename, from '~' where it is within the Home folder ('~/geo/geo.i'), as a shell
   -- would show it. Both are absolute names, and the Home may end with a '/'.

   function is_Readable (Filename : in String) return Boolean;
   --
   -- False for a folder.


   function system_Folders return Vector;
   --
   -- Those which have the headers of many libraries.

   function named_Alike (Filename : in String;   Includer : in String) return Boolean;
   --
   -- Whether the header of the Filename and its Includer are both in a folder of the system
   -- itself, not one below it, and their names begin alike, in 4 characters or more, as those
   -- of a library which keeps its headers there may, which include each other by brackets:
   -- antlr3collections.h includes <antlr3defs.h>, pgtypes_numeric.h <pgtypes.h>, caca0.h
   -- <caca.h>. But not where the Filename is a header of the C library, whose name may begin as
   -- a library's does (a regexp.h's <regex.h>).


   function likely_Root (Filename : in String) return String;
   --
   -- The folder named 'include' which a header is below, if there is one, else its own.


   function tree_Root (Filename : in String) return String;
   --
   -- The folder of the tree of the library which a header is of: that which it is within, of
   -- those of a folder of the system's (/usr/include/tensorflow of its xla headers), else
   -- likely_Root, and none ("") for a header of a folder of the system's itself.


   type Tree is private;
   --
   -- The folders of a tree, as folder_Within listed them last, so that it need not list them again.

   function folder_Within (Name : in String;   Includer : in String;
                                               the_Tree : in out Tree) return String;
   --
   -- The folder of the tree which the Includer is within, below a folder of the system's (else
   -- below likely_Root), which has the include of the Name, the nearest to the Includer, else
   -- "", as where several are as near: TensorFlow's xla headers include
   -- <highwayhash/arch_specific.h>, of /usr/include/tensorflow/external/highwayhash, and its
   -- ynnpack headers <slinky/base/ref_count.h>, of its external/slinky, which its own build
   -- gives the compiler, and which neither gcc nor pkg-config finds. Not of a tree of more
   -- than 10,000 folders, which would be of many libraries. The Includer is an absolute name,
   -- and a Name which is absolute or goes up a folder has none.



private

   type Tree is
      record
         Root    : ada.Strings.unbounded.unbounded_String;     -- That which folder_Within looked in last,
         Folders : Vector;                                     -- and its folders.
      end record;


end swig4ada_GUI.Filenames;
