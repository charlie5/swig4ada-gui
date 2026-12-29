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
   -- a C header, as among the arguments of a macro which declares it. The Line is taken from
   -- where the declaration which it is of begins (as begun_At), as SWIG tells of a declaration
   -- at the line which it ends at, as the '}' of an inline definition, to which another of the
   -- Name may be nearer; but only where that declaration declares the Name, as the body of a
   -- class template is read as one declaration, whose start may be nearer to another.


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


   package line_Vectors is new ada.Containers.Vectors (Positive, Positive);

   function declaring_Lines (Name : in String;   the_Uses : in Use_Vector) return line_Vectors.Vector;
   --
   -- Those which each declaration of the Name begins at, as an interface file names it, so that
   -- of each which a directive acts on, as of each overload of a function, given the Uses of the
   -- header: those which have the scopes of the Name, or more; else, where there are none, those
   -- which leave out outer scopes of the Name, as declared_In takes them. In the order of the
   -- header.


   function begun_At (Line : in Positive;   the_Uses : in Use_Vector) return Natural;
   --
   -- That which the declaration that the Line is of begins at, given the Uses of the header:
   -- that of the last to begin at the Line or ahead of it, as SWIG tells of a declaration at
   -- the line which it ends at. Zero where none does.


   function derived_From (Class : in String;   the_Uses : in Use_Vector) return Filenames.Vector;
   --
   -- The names, with their scopes, of the classes which the Uses define as derived from the Class
   -- itself, as a directive on a member of a class acts on it in those too. A base is taken for
   -- the Class where it leaves out outer scopes of the Class which the derived class is in, as
   -- 'Shape' in 'namespace geo', or where the Class leaves out outer scopes of it. A class
   -- template is not read, as its body is but one declaration.


   type Fit is (Unfit,          -- How well a declaration fits a name: not at all;
                Partly,         -- it leaves out outer scopes which the name has, as where a macro opens a namespace;
                Inner,          -- the name leaves out scopes which it is in,
                inner_Body,     -- and it is a definition, as of a class;
                Exact,          -- it has the scopes which the name has, no more,
                exact_Body);    -- and it is a definition.

   type Match is
      record
         Line : Natural := 0;                                -- That which the declaration begins at, zero for none,
         Fit  : Declaration.Fit := Unfit;                    -- how well it fits,
         Name : ada.Strings.unbounded.unbounded_String;      -- and its name, with the scopes which it is in.
      end record;


   function declared_In (Name : in String;   the_Uses : in Use_Vector) return Match;
   --
   -- A declaration of the Name, as an interface file names it: as seen from the global scope of
   -- the header, given its Uses, and from no line, so that of several which rank alike the first
   -- is chosen. So its Name is 'a::Foo' for 'Foo' in namespace 'a'.
   --
   -- As for declared_At, a declaration which leaves out outer scopes of the Name is chosen when
   -- no other is, as where a macro opens a namespace, but for a class at least, so that that of
   -- 'xercesc_3_3::QName::getPrefix' is of 'QName::getPrefix', but that of 'a::B::f' is not 'f'.
   -- Of declarations in several headers, that which fits best is the one which C++ would choose.


   function defined_At (Name : in String;   Line : in Positive;
                                             Text : in String) return Natural;
   --
   -- The line of the '#define' of the macro of the Name, in the Text of a header, which is the
   -- first after the Line, going round from the end. Zero where there is none, but on the Line.


   function named_At (Name : in String;   Plain : in String) return Natural;
   --
   -- The first line of the Plain text of a header, which is less its comments, as the function
   -- Header.without_Comments gives it, which has the Name as a word, as where a macro declares
   -- it, as 'PNG_EXPORT (..., png_set_longjmp_fn, ...)' does, but not in a literal, nor as the
   -- word of a directive, or 'defined' of an '#if', nor in the message of an '#error' or a
   -- '#warning', as a word of a comment of the interface file, which the editor's tooltip looks
   -- up, may be in such a line ('not', in ICU's). Else the first which pastes it together, by a
   -- macro which joins a prefix or a suffix to its one parameter, as 'mpn_add __MPN (add)' does
   -- '__gmpn_add', where '#define __MPN(x) __gmpn_##x'. Zero where there is none, or the Name
   -- has a scope.


   function declaration_Text (Text : in String;   Line : in Positive;
                                                   Most : in Positive := 4) return String;
   --
   -- The lines of the Text of a header which a declaration that begins on the Line has: up to
   -- that which ends it, by a ';' or a '{', but no more than Most, each less the indentation of
   -- the first, and with a line end between each. "" where the Text has no such Line.


   function declared_Names (the_Uses : in Use_Vector;   Plain : in String) return Header.Name_Set;
   --
   -- Those of what a header declares, given its Uses, each with the scopes which it is in, as
   -- 'geo::Circle::scale', and of the macros which it defines, given its Plain text (as for
   -- named_At): what a directive may name.


   type Near is
      record
         Name     : ada.Strings.unbounded.unbounded_String;     -- With its scopes, as 'geo::Circle::scale'.
         Distance : Positive;                                   -- How many letters must be added, taken out, changed or swapped to make the name which it is near of it.
      end record;

   package near_Vectors is new ada.Containers.Vectors (Positive, Near);

   most_Near : constant := 5;


   procedure add_near_Names (Name : in     String;   the_Uses : in Use_Vector;
                                                      Plain    : in String;
                                                      To       : in out near_Vectors.Vector);
   --
   -- Adds to To the names which a header declares, given its Uses, or defines as macros, given
   -- its Plain text (as for named_At), which are near the Name, as where it is misspelt or the
   -- library has renamed it: those with the scopes of the Name whose last part differs from its
   -- by a letter in four (one at least, and three at most), and those with its last part whose
   -- scopes differ so from its, as where a namespace has a new version. Scopes are compared by
   -- as many of the innermost as both have, so a name is near where the Name leaves out outer
   -- scopes, or has more, as for declared_In, and is given as the Name would have it: that of
   -- 'Exiv2::AsciiValue::clone' is 'AsciiValue::clone' for 'AsciiValue::clnoe'. To is kept in
   -- the order of their distance, then of their names, with each once, and no more than most_Near.


   ------------
   --- Contents
   --

   type Kind is (Functions, Variables, Constants, Structures, Enumerations);
   --
   -- Of what a header declares: its functions, its variables, the constants of its macros, its
   -- structures, unions and classes, and its enumerations.

   subtype included_Kind is Kind range Functions .. Constants;
   --
   -- Of what an '%include' of a header binds, and an '%import' of it does not, as an '%import'
   -- binds the types of a header in full (but one of a module, which binds them itself), with
   -- the members of its classes.

   type Kind_Names is array (Kind) of Filenames.Vector;

   type Content is
      record
         Names     : Kind_Names;              -- Of each kind, with their scopes, each once, in the order of the header.
         Empty     : Filenames.Vector;        -- The structures which have no data members of their own, as a class of functions alone, which an '%include' binds with none too.
         by_Macros : Natural := 0;            -- How many declarations a macro makes, which may be of functions, as png's 'PNG_EXPORT (1, ...);',
         Macros    : Filenames.Vector;        -- and those macros.
      end record;


   function Contents (Text : in String;   is_CPP : in Boolean;
                                           Ahead  : in Header.Known_Macros := (others => <>)) return Content;
   --
   -- That of a header, given its Text, in a module of C++ (swig4ada's '-c++') where is_CPP. The
   -- members of a class are passed over, as they are bound with it, and so is a template, which
   -- only '%template' binds, and a 'static' variable, which has no symbol outside its file, but
   -- where it is a constant. So is a part on a condition which is false to swig4ada, given the
   -- macros which may be defined Ahead of the header (Header.as_Seen), as of '#ifdef _WIN32'.

   function Summary (the_Content : in Content;   most_Names : in Natural := 0) return String;
   --
   -- As '3 functions (a, b, c), a variable (v) and 2 constants (K, ...)': how many there are
   -- of each included_Kind, and of declarations by macros, with up to most_Names of their
   -- names, so what an '%include' of the header binds which an '%import' does not. "" where
   -- there are none.


end swig4ada_GUI.Declaration;
