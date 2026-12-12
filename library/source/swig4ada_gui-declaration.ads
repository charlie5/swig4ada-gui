with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,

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


   ---------
   --- Names
   --

   type Type_Name is
      record
         Name          : ada.Strings.unbounded.unbounded_String;     -- With its namespaces and classes.
         Scope         : ada.Strings.unbounded.unbounded_String;     -- These alone, such as 'foo::Bar::'.
         Alias         : ada.Strings.unbounded.unbounded_String;     -- What a typedef stands for, or empty for any other type.
         is_in_Class   : Boolean;
         is_Template   : Boolean;
         is_Defined    : Boolean;                                    -- Rather than only declared, as by 'class Foo;'.
         is_Hidden     : Boolean;                                    -- It may have a namespace more than the Name has, as a macro begins one.

         is_Uncopyable : Boolean := False;                           -- An object of the class can not be given the value of another.
         Parts         : Filenames.Vector;                           -- If one of these types is so, then the class is too.
      end record;

   package Name_Vectors is new ada.Containers.Vectors (Positive, Type_Name);
   subtype Name_Vector  is     Name_Vectors.Vector;


   function Names (Text : in String) return Name_Vector;
   --
   -- Those of every type, be it an enumeration or one which is declared within a class.


   type Type_Use is
      record
         Line        : Positive;                                   -- That which the declaration begins at.
         Scope       : ada.Strings.unbounded.unbounded_String;     -- What it is within, such as 'foo::Bar::'.
         Names       : Header.Name_Set;                            -- Those which it declares, with no Scope.
         Types       : Filenames.Vector;                           -- What it uses, as in the header, such as 'std::vector<Bar>'.
         is_Template : Boolean;

         is_Definition : Boolean := False;                         -- It ends with a body, as 'class Foo {' does, rather than with ';'.
      end record;

   package Use_Vectors is new ada.Containers.Vectors (Positive, Type_Use);
   subtype Use_Vector  is     Use_Vectors.Vector;


   function Uses (Text : in String) return Use_Vector;
   --
   -- For each declaration. Some of the Types may be the names of other things, such as of a
   -- function or a parameter.


   function qualified (Name : in String;   Line     : in Positive;
                                            the_Uses : in Use_Vector) return String;
   --
   -- What a directive is to name, for the Name which a header has on the Line, given the Uses
   -- of that header. Where the declaration which the Line is in declares the Name, it is given
   -- the namespaces and classes which that is within, as 'foo::Bar::f' for 'f'. Else the Name is
   -- of a parameter, or of what is declared elsewhere, and is as the header has it. A keyword of
   -- C or C++ names nothing, so is "", but for those of the fundamental types, which a template
   -- may be given.


   function is_Keyword (Name : in String) return Boolean;
   --
   -- Of C or C++, such as 'class', or of a fundamental type, such as 'int'.


   function declared_At (Name : in String;   Line     : in Positive;
                                              the_Uses : in Use_Vector) return Natural;
   --
   -- The line which a declaration of the Name begins at, for the Name as a header has it on the
   -- Line, given the Uses of that header. Zero where none declares it, but the declaration which
   -- the Line is in. Of several, that is chosen which is within the scopes which the Line is
   -- in, as C++ would see it from there, and of those the innermost; then a definition, as of a
   -- class, rather than a declaration of it ahead; then the first after the Line, going round
   -- from the end. So a declaration ahead leads to the definition, and that back to it, and an
   -- overload of a function to the next.


   function defined_At (Name : in String;   Line : in Positive;
                                             Text : in String) return Natural;
   --
   -- The line of the '#define' of the macro of the Name, in the Text of a header, which is the
   -- first after the Line, going round from the end. Zero where there is none, but on the Line.


end swig4ada_GUI.Declaration;
