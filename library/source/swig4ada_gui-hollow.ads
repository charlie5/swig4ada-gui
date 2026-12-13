with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Filenames,

     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Hollow
--
-- The types which a binding has bound with nothing in them, as their headers are imported, and
-- what of the binding uses them. swig4ada gives a header which is imported without a module but
-- for its types: each enumeration with no literal but 'nil', so that no value which the library
-- gives fits it, and each structure with no members, so of the wrong size for a structure which
-- has one within it, or for a subprogram which takes or gives one.
--
is
   type Empty_Type is
      record
         Name           : ada.Strings.unbounded.unbounded_String;     -- As the binding has it: 'fann_c.fann_errno_enum', or 'geo_c.Point.Item'.
         is_Enumeration : Boolean;
         Users          : Filenames.Vector;                           -- What of the binding uses it, as 'fann_c.fann_error.errno_f', each once.
      end record;

   package Empty_Vectors is new ada.Containers.Vectors (Positive, Empty_Type);


   function Empty_Types (Specs : in Filenames.Vector) return Empty_Vectors.Vector;
   --
   -- Those which the Specs, the texts of those which a run wrote, bind with nothing in them, and
   -- which the visible part of another package uses: by a member of a record, or by a parameter
   -- or the result of a subprogram. An enumeration counts by a pointer to it too, through which
   -- a value is read or written, but a structure by itself alone.


   type Import is
      record
         Line    : Positive;                                    -- That of an '%import' of a header, in the interface file,
         Name    : ada.Strings.unbounded.unbounded_String;      -- the name which it gives the header, as 'fann_error.h' (Module.Name_in),
         Content : Declaration.Content;                         -- and what the header declares.
      end record;

   package Import_Vectors is new ada.Containers.Vectors (Positive, Import);


   function Messages (Filename : in String;   Imports : in Import_Vectors.Vector;
                                              Types   : in Empty_Vectors.Vector) return String;
   --
   -- A line for each of the Imports of the interface file of the Filename which declares any of
   -- the Types, with its end, as 'fann.i:24: The %import of fann_error.h binds fann_errno_enum
   -- with no literal but nil, though the binding uses it: fann_c.fann_error.errno_f.'. Each type
   -- is told of once, at the first import which declares it: an enumeration by its name, or by
   -- that of the class which it is in, and a structure by the name of its package (Bound.cpp_Words),
   -- but not one to which the header gives no data members of its own (Declaration.Content.Empty).
   -- The types are in the order of the header, the enumerations first, and their users in that
   -- of their names.


   function imported_Name (Message : in String) return String;
   --
   -- The name of the header which a line of Messages tells of, as 'fann_error.h', else "".


end swig4ada_GUI.Hollow;
