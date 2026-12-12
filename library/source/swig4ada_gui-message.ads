with
     swig4ada_GUI.Counts,

     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Message
--
-- Finds the place in a source file which a message of swig4ada is about. Most messages
-- begin with theirs, such as 'foo.i:12: Error: Syntax error in input.'
--
is
   type Place is
      record
         Filename : ada.Strings.unbounded.unbounded_String;     -- As in the message, so it may be relative to the folder which swig4ada ran in.
         Line     : Natural := 0;                               -- Zero for the end of the file.
         Length   : Natural := 0;                               -- How many characters of the message give the place, zero when none do.
      end record;

   function Place_of (Text : in String) return Place;
   --
   -- The Text is one line of the messages. A column may follow the line, as gcc and GNAT give
   -- it ('foo.ads:12:5: error: ...'), and is passed over.

   function is_Progress (Text : in String) return Boolean;
   --
   -- Whether the Text, one line of the messages, is blank or only tells how far swig4ada has
   -- got, as 'Binding function: 'foo'' does. Those are the lines which its 'log' writes. A line
   -- which is neither is a warning or an error, or of a kind not known here, so it is shown.



   -------------
   --- Comparing
   --
   -- The warnings of a run with those of the run before, so as to tell what a change of the
   -- interface file did.
   --

   function Key_of (Text : in String) return String;
   --
   -- The Text, one line of the messages, less the line and column which its place gives, so
   -- that a message is known again when an edit of the interface file has moved its line:
   -- 'm.i:3: Warning 861: ...' is 'm.i: Warning 861: ...'.


   type Tally is private;
   --
   -- How many of each warning, or error, a run gave, by their keys.

   no_Tally : constant Tally;
   --
   -- That of no run, as before the first.

   function Tally_of (Messages : in String) return Tally;
   --
   -- The Messages are all the lines of a run, of which those which tell of progress are passed over.

   function Image    (of_Tally : in Tally)  return String;
   function to_Tally (Image    : in String) return Tally;
   --
   -- The text of a Tally which is known, by which it is kept from one session of the GUI to the
   -- next: a line for each key, of how many there are, a tab and the key.


   package line_Vectors is new ada.Containers.Vectors (Positive, Positive);

   type Comparison is
      record
         is_Compared : Boolean := False;       -- There was a run before.
         Count       : Natural := 0;           -- The warnings and errors of a run,
         Gone        : Natural := 0;           -- of those of the run before, how many it no longer gives,
         Fresh       : line_Vectors.Vector;    -- and the lines, from one, of those which are new.
      end record;

   function compared (Messages : in String;   Before : in Tally) return Comparison;
   --
   -- Where the Messages have more of a key than Before, the last of them are new.

   function Note (the_Comparison : in Comparison) return String;
   --
   -- As '41 warnings: 23 of the run before are gone, and 2 are new, in bold', which is to
   -- follow 'with', and of which the window shows those which are new in bold.



private

   package count_Maps renames Counts.Maps;

   type Tally is
      record
         is_Known : Boolean := False;
         Counts   : count_Maps.Map;
      end record;

   no_Tally : constant Tally := (others => <>);

end swig4ada_GUI.Message;
