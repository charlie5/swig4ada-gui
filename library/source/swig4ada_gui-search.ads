with
     ada.Containers.Vectors;


package swig4ada_GUI.Search
--
-- Finds a text within the interface file, or the source beside it, as the find bar does. A place
-- is counted in characters from the start of the text, as Gtk counts them, not in the bytes of
-- UTF-8.
--
is
   type Match is
      record
         Offset : Natural;     -- Of its first character.
         Length : Natural;     -- In characters.
      end record;

   package Match_Vectors is new ada.Containers.Vectors (Positive, Match);
   subtype Match_Vector  is     Match_Vectors.Vector;


   function Matches_in (Text : in String;   Pattern     : in String;
                                            match_Case  : in Boolean;
                                            whole_Words : in Boolean) return Match_Vector;
   --
   -- Each place where the Pattern is in the Text, in order, none overlapping the one before.
   -- Both are UTF-8. Unless match_Case, a letter matches either case of itself. With whole_Words,
   -- where the Pattern begins with a character of a word (a letter, a digit or '_'), the Text
   -- has none just ahead of the place, and where it ends with one, none just after, so that
   -- 'free' is not found in 'xmlFree' nor 'Shape' in 'Shapes', but 'free (' is in 'free (p)'.
   -- There are none of an empty Pattern.


   function following (the_Matches : in Match_Vector;   From   : in Natural) return Natural;
   function preceding (the_Matches : in Match_Vector;   Before : in Natural) return Natural;
   --
   -- The index of the first match which begins at or after the offset From, or of the last one
   -- which begins before the offset Before. Where there is none, the search wraps around, to
   -- the first match or to the last. Zero when there are no matches.

   function first_at  (the_Matches : in Match_Vector;   From   : in Natural) return Positive;
   --
   -- The index of the first match which begins at or after the offset From, without wrapping
   -- around: one past the last when none does. It halves the matches, as there may be many.

   function index_of  (the_Matches : in Match_Vector;   Offset : in Natural;
                                                        Length : in Natural) return Natural;
   --
   -- That of the match which is just the span, as the selection may be, else zero.


   type Position is
      record
         Line   : Natural := 0;     -- Counted from 1, or zero where the text gives none,
         Column : Natural := 0;     -- and so is the column.
      end record;

   function Position_of (Text : in String) return Position;
   --
   -- That which the user typed to go to: a line ('120'), or a line and its column ('120:5'),
   -- with blanks around them as may be. Anything else, as a line or a column of zero, gives
   -- none.


end swig4ada_GUI.Search;
