with
     ada.Strings.UTF_Encoding.wide_wide_Strings,
     ada.Strings.wide_wide_Fixed,
     ada.wide_wide_Characters.Handling;


package body swig4ada_GUI.Search
is

   function Matches_in (Text : in String;   Pattern    : in String;
                                            match_Case : in Boolean) return Match_Vector
   --
   -- Each is decoded, so that an index is that of a character.
   --
   is
      use
           ada.Strings.UTF_Encoding,
           ada.Strings.UTF_Encoding.wide_wide_Strings;

      function folded (Item : in wide_wide_String) return wide_wide_String
      is (if match_Case then Item
                        else ada.wide_wide_Characters.Handling.to_Lower (Item));     -- Which keeps the length.

      the_Text    : constant wide_wide_String := folded (Decode (Text));
      the_Pattern : constant wide_wide_String := folded (Decode (Pattern));

      Mark   : constant Natural := (if         Text'Length >= BOM_8'Length     -- Decoding leaves out the mark of the order of bytes,
                                      and then Text (Text'First .. Text'First + BOM_8'Length - 1) = BOM_8
                                    then 1 else 0);                             -- which Gtk counts as a character.
      Result :          Match_Vector;
      From   :          Positive := the_Text'First;
      Found  :          Natural;
   begin
      if        the_Pattern'Length = 0
        or else the_Pattern'Length > the_Text'Length
      then
         return Result;
      end if;

      while From <= the_Text'Last
      loop
         Found := ada.Strings.wide_wide_Fixed.Index (the_Text, the_Pattern, From);
         exit when Found = 0;

         Result.append (Match' (Offset => Found - the_Text'First + Mark,
                                Length => the_Pattern'Length));

         From := Found + the_Pattern'Length;
      end loop;

      return Result;
   end Matches_in;



   function following (the_Matches : in Match_Vector;   From : in Natural) return Natural
   is
   begin
      for Each in the_Matches.first_Index .. the_Matches.last_Index
      loop
         if the_Matches (Each).Offset >= From
         then
            return Each;
         end if;
      end loop;

      return (if the_Matches.is_Empty then 0 else the_Matches.first_Index);
   end following;



   function preceding (the_Matches : in Match_Vector;   Before : in Natural) return Natural
   is
   begin
      for Each in reverse the_Matches.first_Index .. the_Matches.last_Index
      loop
         if the_Matches (Each).Offset < Before
         then
            return Each;
         end if;
      end loop;

      return (if the_Matches.is_Empty then 0 else the_Matches.last_Index);
   end preceding;



   function index_of (the_Matches : in Match_Vector;   Offset : in Natural;
                                                       Length : in Natural) return Natural
   is
   begin
      for Each in the_Matches.first_Index .. the_Matches.last_Index
      loop
         if         the_Matches (Each).Offset = Offset
           and then the_Matches (Each).Length = Length
         then
            return Each;
         end if;
      end loop;

      return 0;
   end index_of;


end swig4ada_GUI.Search;
