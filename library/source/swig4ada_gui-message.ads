with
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


end swig4ada_GUI.Message;
