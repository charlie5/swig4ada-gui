with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Directive,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,
     swig4ada_GUI.Macro,

     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Coverage
--
-- What the headers which an interface file binds declare, that the binding which a run of
-- swig4ada wrote lacks, and what tells why: a directive which leaves it out, or a message of
-- the run about its declaration, as a warning that it can not be bound.
--
is
   type Binding is private;
   --
   -- What a run wrote, by the names of C and C++ which it binds.

   function to_Binding (Wrapper : in String;   Specs : in Filenames.Vector) return Binding;
   --
   -- Of the text of the Wrapper file which a run wrote, and the texts of its Specs.

   function is_Bound (the_Binding : in Binding;   Name : in String;
                                                  Kind : in Declaration.Kind) return Boolean;
   --
   -- Whether the binding has the function, variable or constant of the Name, with its scopes,
   -- as Declaration.Contents gives it. A function is bound where the wrapper calls it ('geo::make
   -- ('), or calls it with scopes outside those of the Name, as where a macro opens a namespace;
   -- a variable where a spec imports its symbol (that of 'count' of namespace 'geo' is
   -- '_ZN3geo5countE'); and a constant where a spec declares one of its name, as swig4ada gives
   -- it ('the_null' for 'null', Bound.cpp_Words). A variable or a constant counts by either, as
   -- what is a variable to Declaration may be a constant to swig4ada, or the other way. A
   -- structure or an enumeration counts as bound.


   type Reason is (by_Directive,     -- A directive of the interface file leaves it out, renames it ('$ignore') or silences its warnings.
                   by_Message,       -- A message of the run is about its declaration, as a warning that it can not be bound.
                   by_Condition,     -- Neither, but it is within a part of the header which swig4ada may not see, as of '#ifdef Z_LARGE64'.
                   Untold);          -- None tells: swig4ada may have left it out without a word.

   type Told is
      record
         Line : Positive := 1;                               -- That of a header which a message of the run is about,
         Text : ada.Strings.unbounded.unbounded_String;      -- and the message, with its place.
      end record;

   package told_Vectors is new ada.Containers.Vectors (Positive, Told);


   type Unbound is
      record
         Header  : ada.Strings.unbounded.unbounded_String;     -- As the messages are to name it.
         Name    : ada.Strings.unbounded.unbounded_String;     -- With its scopes, as Declaration.Contents gives it.
         Line    : Positive := 1;                              -- That which its declaration begins at, or the '#define' of its macro.
         Why     : Reason   := Untold;
         Message : Told;                                       -- Which tells why, where it is by_Message,
         Part    : ada.Strings.unbounded.unbounded_String;     -- or the directive which begins the part, as ''#ifdef Z_LARGE64' of line 1988', where by_Condition,
         Opened  : ada.Strings.unbounded.unbounded_String;     -- and that of its '#if', where the part is of an '#elif' or '#else', else empty.
      end record;

   package Unbound_Vectors is new ada.Containers.Vectors (Positive, Unbound);


   function Unbound_in (Header      : in String;
                        Text        : in String;
                        Content     : in Declaration.Content;
                        the_Uses    : in Declaration.Use_Vector;
                        Doubtful    : in swig4ada_GUI.Header.Unseen_Lines;
                        Messages    : in told_Vectors.Vector;
                        Directives  : in Directive.named_Vectors.Vector;
                        Renamings   : in Macro.Name_Maps.Map;
                        the_Binding : in Binding) return Unbound_Vectors.Vector;
   --
   -- The functions, variables and constants of the Content of a header, of the Text and with
   -- the_Uses, which the binding lacks, in the order of the Content, each with why, of the
   -- Messages of the run about the header, the Directives of the interface file and the parts
   -- of the header which swig4ada may not see (Header.doubtful_Parts), of each of its lines,
   -- by its number, as Doubtful gives them. The Header is the name of the header, as the
   -- messages are to give it. A directive acts on a name where it is an
   -- '%ignore', a '%rename' or a '%warnfilter' of it with all its scopes, or with the outer
   -- left out, or none ('%ignore f;' leaves out each 'f'), or with scopes outside them, as where
   -- a macro opens a namespace (Directive.Names_in gives that of '::f' as 'f'). A constant which
   -- a '%rename' acts on is left out, as it is bound by another name. A function or variable
   -- whose last part a macro renames, as the Renamings of Macro.Renamings, is looked for by the
   -- name which swig4ada sees in its place, and a directive acts on that alone ('%ignore
   -- u_errorName_78;'), so the name of one after the macro is to be given renamed.

   function checked_Count (Content : in Declaration.Content) return Natural;
   --
   -- How many functions, variables and constants it has, as Unbound_in reads them.


   function Report (Unbounds : in Unbound_Vectors.Vector;   Checked : in Natural;
                                                            Most    : in Positive := 100) return String;
   --
   -- A line for each of the Unbounds which a directive does not leave out, up to Most of them,
   -- with its end, at its declaration: 'fann_data.h:101: FANN_TRAIN_NAMES is not bound, as the
   -- run's Warning 861 tells.', 'zlib.h:1989: gzopen64 is not bound: it is within a part which
   -- swig4ada may not see, that of '#ifdef Z_LARGE64' of line 1988.', or 'fann.h:220: fann_foo
   -- is not bound, though nothing tells why.'. Then one which counts them, of the Checked, with
   -- its end: 'The binding lacks 3 of the 20 functions, variables and constants which the
   -- headers that the file binds declare: 2 which its directives leave out, and 1 whose
   -- declaration a message of the run is about.'. "" where there are no Unbounds.

   function Note (Unbounds : in Unbound_Vectors.Vector;   Checked : in Natural) return String;
   --
   -- Of the Unbounds, for the status: 'The binding lacks 3 of the 20 functions, variables and
   -- constants which its headers declare.', or 'The binding has all the 20 functions, ...'. ""
   -- where none are Checked.

   function unbound_Name (Message : in String) return String;
   --
   -- The name which a line of a Report tells of, as 'fann_foo', else "".



private

   type Binding is
      record
         Called    : Header.Name_Set;     -- What the wrapper calls, with the scopes which it gives ('geo::make'),
         Suffixes  : Header.Name_Set;     -- and those less each of their outer scopes ('make').
         Symbols   : Header.Name_Set;     -- What the specs import, by the names of the symbols.
         Constants : Header.Name_Set;     -- The names which C may give those which the specs declare (Bound.cpp_Words).
      end record;

end swig4ada_GUI.Coverage;
