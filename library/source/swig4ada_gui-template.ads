with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,

     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Template
--
-- Finds which instance of a template a type is, to be given a name in an interface file by
-- '%template'. The type is written as in the header which uses it, so its names must be found
-- among those which the headers declare.
--
is
   ---------
   --- Table
   --

   type Table is private;
   --
   -- The types which the headers declare.

   procedure add (Filename : in String;   Names : in     Declaration.Name_Vector;
                                          To    : in out Table);

   procedure read_Namespace (swig_Type : in String;   To : in out Table);
   --
   -- Where a macro begins the namespace of the headers, the name of it is found in the types
   -- which a message has, such as 'foo::Bar<(foo::Baz)>'.

   function  has (Self : in Table;   Name : in String) return Boolean;
   --
   -- Whether a type has the Name, in any namespace or class, and whatever the case of its letters.


   ------------
   --- Instance
   --

   type Item is
      record
         Text       : ada.Strings.unbounded.unbounded_String;     -- Such as 'std::vector<foo::Bar>', with each name in full, or empty when it needs only its Files.
         Key        : ada.Strings.unbounded.unbounded_String;     -- The same for every way to write the type.

         Name       : ada.Strings.unbounded.unbounded_String;     -- What Ada may call it, such as 'Bar_Vector',
         long_Name  : ada.Strings.unbounded.unbounded_String;     -- or when that is taken, such as 'foo_Bar_Vector'.
         is_Typedef : Boolean := False;                           -- The Name is that of a typedef of the type.

         Files      : Filenames.Vector;                           -- The files of swig4ada's library which it needs, such as 'std_vector.i',
         Headers    : Filenames.Vector;                           -- and those which declare what it is made of.
      end record;

   package Vectors is new ada.Containers.Vectors (Positive, Item);
   subtype Vector  is     Vectors.Vector;


   function to_Instances (Text : in String;   Scope  : in String;
                                              Within : in Table) return Vector;
   --
   -- That which the type is, after those which it is made of. The Scope is where the Text is
   -- used, such as 'foo::Bar::'.
   --
   -- There are none when the type is of no template, or when an instance of it may not be one
   -- which swig4ada, or the compiler of its wrapper file, could make.

   function to_CPP (swig_Type : in String) return String;
   --
   -- 'std::vector<int>' for the 'std::vector<(int)>' which a message has, or "" when it is
   -- not of a kind which can be written so.

   function standard_String (Text : in String;   Scope  : in String;
                                                 Within : in Table) return String;
   --
   -- The name of the typedef, with its namespaces, when the type is one of a string whose
   -- allocator can not be worked out by SWIG but may be that of 'std::string'. Otherwise it is "".



private

   type Known_Type is
      record
         Declared : Declaration.Type_Name;
         Filename : ada.Strings.unbounded.unbounded_String;
      end record;

   package Type_Maps is new ada.Containers.indefinite_ordered_Maps (String, Known_Type);
   package Name_Maps is new ada.Containers.indefinite_ordered_Maps (String, String);


   type Table is
      record
         Types       : Type_Maps.Map;       -- By their names in full.
         short_Names : Name_Maps.Map;       -- The name in full, or "" when there is more than one, by the name without some of its namespaces.
         plain_Names : Header.Name_Set;     -- With no namespaces, in lower case.

         Namespace   : ada.Strings.unbounded.unbounded_String;     -- That which a macro begins, such as 'foo::',
         has_Space   : Boolean := False;                           -- when it is known, though it may be none.
      end record;

end swig4ada_GUI.Template;
