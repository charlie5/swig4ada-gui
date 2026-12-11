with
     swig4ada_GUI.Filenames,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Module
--
-- Finds what must be known of an interface file, for the interface file of another module
-- to import it.
--
is
   type Item is
      record
         Filename : ada.Strings.unbounded.unbounded_String;     -- The absolute name of the interface file.
         Name     : ada.Strings.unbounded.unbounded_String;     -- As its '%module' gives it, or empty when it has none.

         Bound    : Filenames.Vector;                           -- The headers which the module binds, as absolute names.
         Imported : Filenames.Vector;                           -- Those of them which are bound by a module that it imports.
         Known    : Filenames.Vector;                           -- Those of which it has but the types and macros.

         Folders  : Filenames.Vector;                           -- Where its files are found, beside its own folder.
         Options  : Filenames.Vector;                           -- The others which it must be read with, one to each element.
         is_CPP   : Boolean := False;
      end record;

   package Vectors is new ada.Containers.Vectors (Positive, Item);
   subtype Vector  is     Vectors.Vector;


   function to_Module (Filename : in String;   Options : in String) return Item;
   --
   -- The Options are those which the binding of the module itself is generated with.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when the interface file can not be read. Any
   -- file which that includes is passed over when it can not be found.

   function Name_in   (Line : in String;   Directive : in String) return String;
   --
   -- The name of the file which the Line of an interface file includes, or the like, or "" when
   -- the Line is not of the Directive. The name may be within "", within <> or bare.


end swig4ada_GUI.Module;
