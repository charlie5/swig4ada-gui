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

   function to_Draft (Headers : in Filenames.Vector;
                      Modules : in Module.Vector := []) return Item;
   --
   -- The other headers of the library which these include are put in too, and all are in the
   -- order which swig4ada needs them, each after those whose types it uses. Where one is
   -- needed but for its simple types and macros, and defines no structure nor enumeration,
   -- whose members and literals an '%import' leaves out, it is by an '%import', which does
   -- not bind it, with a comment of what an '%include' would bind (Declaration.Summary). One
   -- which is included only on some condition is put in as a comment.
   --
   -- The Modules are imported, and the headers which they have are left out.
   --
   -- Raises 'nothing_to_Bind' when there are no headers but those which the Modules bind, and
   -- the exceptions of ada.IO_Exceptions when a header can not be read.


end swig4ada_GUI.Draft;
