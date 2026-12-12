with
     ada.Containers.indefinite_Vectors;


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


end swig4ada_GUI.Filenames;
