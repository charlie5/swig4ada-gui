with
     GNAT.Regpat,
     ada.Characters.latin_1,
     ada.Strings.fixed;


package body swig4ada_GUI.Message
is
   place_Pattern : constant GNAT.Regpat.Pattern_Matcher := GNAT.Regpat.compile ("^((.+?):([0-9]{1,9}|EOF)(:[0-9]{1,9})?): ");     -- The column is that of a compiler.


   function Place_of (Text : in String) return Place
   is
      use
           GNAT.Regpat,
           ada.Strings.unbounded;

      Found : Match_array (0 .. 3);
   begin
      match (place_Pattern, Text, Found);

      if Found (0) = no_Match
      then
         return (others => <>);
      end if;

      declare
         Line : constant String := Text (Found (3).First .. Found (3).Last);
      begin
         return (Filename => to_unbounded_String (Text (Found (2).First .. Found (2).Last)),
                 Line     => (if Line = "EOF" then 0 else Natural'Value (Line)),
                 Length   => Found (1).Last - Found (1).First + 1);
      end;
   end Place_of;



   function is_Progress (Text : in String) return Boolean
   is
      function begins_with (Prefix : in String) return Boolean
      is (        Text'Length >= Prefix'Length
          and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

   begin
      return    (for all Each of Text => Each in ' ' | ada.Characters.latin_1.HT | ada.Characters.latin_1.CR)
        or else Text in "Parsing C headers."
                      | "Pruning out unknown C types."
                      | "Pruning out C variables."
                      | "Pruning out C functions."
                      | "Transforming the main module."
                      | "Creating source for the main module."
                      | "Ada binding generated."
        or else begins_with ("Processing module: '")
        or else begins_with ("Binding function: '")
        or else begins_with ("Creating package '")
        or else begins_with ("Creating package body '");     -- Of '-thicken'.
   end is_Progress;



   -------------
   --- Comparing
   --

   function Key_of (Text : in String) return String
   is
      the_Place : constant Place := Place_of (Text);
   begin
      if the_Place.Length = 0
      then
         return Text;
      end if;

      return ada.Strings.unbounded.to_String (the_Place.Filename) & Text (Text'First + the_Place.Length .. Text'Last);
   end Key_of;



   procedure for_each_Line (Messages : in String;
                            Process  : not null access procedure (Line   : in String;
                                                                  Number : in Positive))
   --
   -- Of the Messages, from one, but those which tell of progress.
   --
   is
      First  : Positive := Messages'First;
      Last   : Natural;
      Number : Positive := 1;
   begin
      while First <= Messages'Last
      loop
         Last := ada.Strings.fixed.Index (Messages, [1 => ada.Characters.latin_1.LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         if not is_Progress (Messages (First .. Last))
         then
            Process (Messages (First .. Last), Number);
         end if;

         First  := Last   + 2;
         Number := Number + 1;
      end loop;
   end for_each_Line;



   function Tally_of (Messages : in String) return Tally
   is
      Result : Tally := (is_Known => True,
                         others   => <>);


      procedure add (Line   : in String;
                     Number : in Positive)
      is
         pragma Unreferenced (Number);
      begin
         Counts.add (Key_of (Line), To => Result.Counts);
      end add;

   begin
      for_each_Line (Messages, add'Access);
      return Result;
   end Tally_of;



   function Image (of_Tally : in Tally) return String
   is
   begin
      return Counts.Image (of_Tally.Counts);
   end Image;



   function to_Tally (Image : in String) return Tally
   is
   begin
      return (is_Known => True,
              Counts   => Counts.Value (Image));
   end to_Tally;



   function compared (Messages : in String;   Before : in Tally) return Comparison
   is
      Left   : count_Maps.Map := Before.Counts;     -- Those of the run before which are yet to be matched.
      Result : Comparison     := (is_Compared => Before.is_Known,
                                  others      => <>);


      procedure add (Line   : in String;
                     Number : in Positive)
      is
         Cursor : count_Maps.Cursor;
      begin
         Result.Count := Result.Count + 1;

         if not Before.is_Known
         then
            return;
         end if;

         Cursor := Left.find (Key_of (Line));

         if not count_Maps.has_Element (Cursor)
         then
            Result.Fresh.append (Number);

         elsif count_Maps.Element (Cursor) = 1
         then
            Left.delete (Cursor);

         else
            Left.replace_Element (Cursor, count_Maps.Element (Cursor) - 1);
         end if;
      end add;

   begin
      for_each_Line (Messages, add'Access);

      for Each of Left
      loop
         Result.Gone := Result.Gone + Each;
      end loop;

      return Result;
   end compared;



   function Note (the_Comparison : in Comparison) return String
   is
      function Image (Count : in Natural) return String
      is (ada.Strings.fixed.trim (Count'Image, ada.Strings.Left));

      Count    : constant Natural := the_Comparison.Count;
      Gone     : constant Natural := the_Comparison.Gone;
      Fresh    : constant Natural := Natural (the_Comparison.Fresh.Length);

      Warnings : constant String  := (if    Count = 0 then "no warnings"
                                      elsif Count = 1 then "1 warning"
                                      else                 Image (Count) & " warnings");

      are_Gone : constant String  := (if    Count = 0 and Gone = 1 then "the one of the run before is gone"
                                      elsif Count = 0              then "the" & Gone'Image & " of the run before are gone"
                                      elsif Gone  = 1              then "1 of the run before is gone"
                                      else                              Image (Gone) & " of the run before are gone");

      are_New  : constant String  := (if Fresh = 1 then "1 is new, in bold"
                                                   else Image (Fresh) & " are new, in bold");
   begin
      if    not the_Comparison.is_Compared then   return Warnings;
      elsif Gone = 0 and Fresh = 0         then   return Warnings & ", the same as the run before";
      elsif Fresh = 0                      then   return Warnings & ": " & are_Gone;
      elsif Gone  = 0                      then   return Warnings & ": " & are_New;
      else                                        return Warnings & ": " & are_Gone & ", and " & are_New;
      end if;
   end Note;


end swig4ada_GUI.Message;
