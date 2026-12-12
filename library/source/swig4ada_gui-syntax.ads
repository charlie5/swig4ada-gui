with
     ada.Containers.Vectors;


package swig4ada_GUI.Syntax
--
-- Finds the parts of an interface file which the editor colours: its comments, its directives,
-- the words of the preprocessor, its strings and the names of files, and the code which it
-- gives the wrapper between '%{' and '%}'.
--
is
   type Kind is (Comment, Directive, Preprocessor, Literal, Code);

   type Span is
      record
         Kind  : Syntax.Kind;
         First : Positive;     -- The index of its first character in the text,
         Last  : Natural;      -- and of its last.
      end record;

   package Span_Vectors is new ada.Containers.Vectors (Positive, Span);
   subtype Span_Vector  is     Span_Vectors.Vector;


   function Spans_of (Text : in String) return Span_Vector;
   --
   -- In the order of their first characters. The others may be within a span of code, which
   -- is from the character after its '%{' to the one before its '%}', or to the end of the Text
   -- where it has none. Within it is C, which SWIG does not read: a '%' begins no directive,
   -- and a comment or a string ends at the '%}' at the latest, as the block does.


end swig4ada_GUI.Syntax;
