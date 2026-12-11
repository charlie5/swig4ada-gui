with
     ada.Containers.indefinite_Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Draft
--
-- Drafts the interface file of a library from its headers, for the user to carry on from.
--
is
   package Filename_Vectors is new ada.Containers.indefinite_Vectors (Positive, String);
   subtype Filename_Vector  is     Filename_Vectors.Vector;


   type Item is
      record
         Name    : ada.Strings.unbounded.unbounded_String;     -- Of the library, such as 'foo'. Its module is 'foo_c'.
         Text    : ada.Strings.unbounded.unbounded_String;     -- The interface file.
         Options : ada.Strings.unbounded.unbounded_String;     -- What swig4ada must be given with it.
      end record;

   function to_Draft (Headers : in Filename_Vector) return Item
     with Pre => not Headers.is_Empty;
   --
   -- The other headers of the library which these include are put in too, and all are in the
   -- order which swig4ada needs them, each after those whose types it uses. Where one is
   -- needed but for its simple types and macros, it is by an '%import', which does not bind
   -- it. One which is included only on some condition is put in as a comment.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when a header can not be read.


end swig4ada_GUI.Draft;
