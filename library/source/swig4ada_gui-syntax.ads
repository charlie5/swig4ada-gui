with
     ada.Containers.Vectors,
     ada.Strings.unbounded;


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


   function Ada_Spans_of (Text : in String) return Span_Vector;
   --
   -- Those of Ada, as of the specs which swig4ada writes, shown in the source: its comments, its
   -- reserved words, which are coloured as directives are, and its strings and characters, as
   -- literals. A word after an apostrophe is an attribute ('Access), and an apostrophe after a
   -- name begins one, or a qualified expression, rather than a character (Item'Class).


   type Bracket is
      record
         First : Natural := 0;     -- The index of its first character in the text, or 0 where there is none,
         Last  : Natural := 0;     -- and of its last, as the '{' of '%{'.
      end record;

   type Bracket_Pair is
      record
         Own   : Bracket;     -- That at a place,
         Match : Bracket;     -- and that which it pairs with.
      end record;

   package bracket_Vectors is new ada.Containers.Vectors (Positive, Bracket_Pair);
   subtype Bracket_Vector  is     bracket_Vectors.Vector;

   function Brackets_of (Text  : in String;
                         Spans : in Span_Vector) return Bracket_Vector;
   --
   -- Each bracket of the Text, of which the Spans are those of Spans_of or of Ada_Spans_of, in
   -- the order of the Text: a '(', ')', '[', ']', '{' or '}', or the '%{' or '%}' of a block of
   -- code. With each is that which it pairs with, of its kind, in the text which it is in: the
   -- code of its block, else that outside of each block, but for the Spans, as comments and
   -- strings, which have none. Its Match is none where it has no pair, as an unclosed '%{'.

   function Brackets_at (Brackets : in Bracket_Vector;   Index : in Positive) return Bracket_Pair;
   --
   -- That of the Brackets whose own bracket the character at the Index is of, else that which
   -- the character before it is of, as where the cursor is just after it; or none. The Index
   -- may be of a character past the text, as the cursor may be at its end. The places may be
   -- of bytes, as Brackets_of gives them, or of characters, counted from 1, as Gtk counts them.

   function Brackets_at (Text : in String;   Index : in Positive) return Bracket_Pair;
   --
   -- Of the Text of an interface file: Brackets_at (Brackets_of (Text, Spans_of (Text)), Index).


   type Heading is
      record
         Line   : Positive;                                   -- That of its directive, counted from 1,
         Column : Positive;                                   -- the column which that begins at,
         Text   : ada.Strings.unbounded.unbounded_String;     -- and its line, from there.
      end record;

   package heading_Vectors is new ada.Containers.Vectors (Positive, Heading);

   function Outline_of (Text : in String) return heading_Vectors.Vector;
   --
   -- A heading for each line of the Text of an interface file which begins with a directive or
   -- a word of the preprocessor, after its blanks, in their order, so that the user may go to
   -- it: but for the '%}' which ends a block of code, and for the lines of the code itself, as
   -- its '#include', which are of C. Its text is the line, from there, less a comment after it
   -- and the blanks at its end. Where that ends with the '%{' of a block, the first line of its
   -- code which is not blank is added, as '%{ #include "geo.h"', as a block has no name.


   function Indentation (Line : in String) return String;
   --
   -- The blanks and tabs which the Line begins with, as the line which Return begins after it
   -- is given, where the Line is that of the cursor, up to the cursor.


   function Swapped (First : in String;   Second : in String) return String;
   --
   -- The lines of the Second, then those of the First, where the First, of whole lines, is just
   -- ahead of the Second in a text, as when lines are moved up past the First or down past the
   -- Second. Where the Second has no line end at its last, as the last line of a text, it is
   -- given that of the First, so that the text still ends as it did.


   function are_Commented (Lines : in String) return Boolean;
   function Toggled       (Lines : in String) return String;
   --
   -- Whether each line of the Lines which is not blank begins with '//' after its indentation,
   -- there being one at least; and the Lines with that '//' taken away of each, with a blank
   -- after it, where they are, else with '// ' put ahead of each which is not blank, at the
   -- least indentation of them, so that they stay aligned. Blank lines are left as they are, as
   -- is the end of the last line, if it has one.


end swig4ada_GUI.Syntax;
