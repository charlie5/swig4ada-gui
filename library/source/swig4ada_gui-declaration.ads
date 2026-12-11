with
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Declaration
--
-- Finds declarations in a C or C++ header, as they must be written in an interface file.
-- Like 'Header', it only looks the header over, so may not find one which is there.
--
is
   type Item is
      record
         Name : ada.Strings.unbounded.unbounded_String;     -- With its namespaces, such as 'foo::Bar'.
         Text : ada.Strings.unbounded.unbounded_String;     -- Of one line.
      end record;

   package Vectors is new ada.Containers.Vectors (Positive, Item);
   subtype Vector  is     Vectors.Vector;


   function Types (Text : in String) return Vector;
   --
   -- In the order of the header. A type is there more than once when the header declares it in
   -- more than one way, as on different conditions. A structure or a class is declared without
   -- its members. An enumeration is left out, as it can not be declared without its literals,
   -- and so is a type which is declared within a class.

   function Subject (Text : in String;   Name : in String;
                                         Line : in Positive;
                                         is_CPP : in Boolean) return String;
   --
   -- What an '%ignore' must name to apply to the function or variable of the Name which is
   -- declared nearest to the Line, and to no other: 'f' in C, and 'foo::Bar::f (int x) const'
   -- in C++. It is "" when there is no such declaration, unless the Name is seen elsewhere in
   -- a C header, as among the arguments of a macro which declares it.


end swig4ada_GUI.Declaration;
