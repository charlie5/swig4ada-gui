with
     ada.Strings.fixed,
     ada.wide_wide_Characters.Handling;


package body swig4ada_GUI.Search
is

   procedure read_Character (Text : in String;   Index : in out Positive;
                                                 Char  :    out wide_wide_Character)
   --
   -- Decodes the character of UTF-8 which begins at the Index, and moves the Index past it. A
   -- byte which begins no character, or whose character is cut short, is taken for one of its
   -- own (Gtk gives no such text).
   --
   is
      Lead  : constant Natural := Character'Pos (Text (Index));
      Count :          Natural;     -- Of the bytes which follow the lead.
      Code  :          Natural;
   begin
      if    Lead < 16#80#              then   Count := 0;   Code := Lead;
      elsif Lead in 16#C0# .. 16#DF#   then   Count := 1;   Code := Lead - 16#C0#;
      elsif Lead in 16#E0# .. 16#EF#   then   Count := 2;   Code := Lead - 16#E0#;
      elsif Lead in 16#F0# .. 16#F7#   then   Count := 3;   Code := Lead - 16#F0#;
      else                                    Count := 0;   Code := Lead;
      end if;

      if Count > Text'Last - Index
      then
         Count := 0;
         Code  := Lead;
      end if;

      for Each in 1 .. Count
      loop
         if Character'Pos (Text (Index + Each)) not in 16#80# .. 16#BF#
         then
            Count := 0;
            Code  := Lead;
            exit;
         end if;
      end loop;

      for Each in 1 .. Count
      loop
         Code := Code * 64 + Character'Pos (Text (Index + Each)) - 16#80#;
      end loop;

      Char  := wide_wide_Character'Val (Code);
      Index := Index + 1 + Count;
   end read_Character;



   function is_of_Word (Char : in wide_wide_Character) return Boolean
   is (       Char in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'
       or else (    wide_wide_Character'Pos (Char) >= 16#80#
                and (   ada.wide_wide_Characters.Handling.is_Letter (Char)
                     or ada.wide_wide_Characters.Handling.is_Digit  (Char))));



   function Matches_in (Text : in String;   Pattern     : in String;
                                            match_Case  : in Boolean;
                                            whole_Words : in Boolean) return Match_Vector
   --
   -- The Text is read a character at a time, so that an offset is that of a character, and so
   -- that it is not copied: a header may be large (simdjson.h is of 11 MB), and a copy on the
   -- stack overflows it.
   --
   is
      function folded (Char : in wide_wide_Character) return wide_wide_Character
      is (if    match_Case                                then Char
          elsif Char in 'A' .. 'Z'                        then wide_wide_Character'Val (wide_wide_Character'Pos (Char) + 32)
          elsif wide_wide_Character'Pos (Char) < 16#80#   then Char
          else                                                 ada.wide_wide_Characters.Handling.to_Lower (Char));


      function decoded (Item : in String) return wide_wide_String
      --
      -- Folded, unless the case is to match.
      --
      is
         Result : wide_wide_String (1 .. Item'Length);     -- At most a character for each byte.
         Last   : Natural  := 0;
         Index  : Positive := Item'First;
      begin
         while Index <= Item'Last
         loop
            Last := Last + 1;
            read_Character (Item, Index, Result (Last));
            Result (Last) := folded (Result (Last));
         end loop;

         return Result (1 .. Last);
      end decoded;


      the_Pattern : constant wide_wide_String := decoded (Pattern);

      Result : Match_Vector;
      From   : Positive            := Text'First;     -- The index of the character which may begin a match,
      Offset : Natural             := 0;              -- its offset,
      Before : wide_wide_Character := ' ';            -- and the character ahead of it, none being of a word.


      function is_Bounded (After : in Positive) return Boolean
      --
      -- Whether the match which begins at From and ends ahead of the index After is not a part
      -- of a word, where the Pattern's ends are of one.
      --
      is
         Index : Positive            := After;
         Next  : wide_wide_Character := ' ';
      begin
         if After <= Text'Last
         then
            read_Character (Text, Index, Next);
         end if;

         return     not (is_of_Word (the_Pattern (the_Pattern'First)) and is_of_Word (Before))
            and then not (is_of_Word (the_Pattern (the_Pattern'Last))  and is_of_Word (Next));
      end is_Bounded;

   begin
      if the_Pattern'Length = 0
      then
         return Result;
      end if;

      while From <= Text'Last
      loop
         declare
            Index : Positive := From;
            Next  : Positive;              -- That of the character after the one at From.
            First : wide_wide_Character;   -- The one at From.
            Char  : wide_wide_Character;
            Count : Natural  := 0;         -- Of the characters of the Pattern which match.
         begin
            read_Character (Text, Index, Char);
            Next  := Index;
            First := Char;

            if folded (Char) = the_Pattern (the_Pattern'First)
            then
               Count := 1;

               while Count < the_Pattern'Length
                 and then Index <= Text'Last
               loop
                  read_Character (Text, Index, Char);
                  exit when folded (Char) /= the_Pattern (the_Pattern'First + Count);

                  Count := Count + 1;
               end loop;
            end if;

            if         Count = the_Pattern'Length
              and then (not whole_Words or else is_Bounded (After => Index))
            then
               Result.append (Match' (Offset => Offset,
                                      Length => the_Pattern'Length));
               From   := Index;
               Offset := Offset + the_Pattern'Length;
               Before := Char;     -- The last of the match.
            else
               From   := Next;
               Offset := Offset + 1;
               Before := First;
            end if;
         end;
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



   function first_at (the_Matches : in Match_Vector;   From : in Natural) return Positive
   is
      Low  : Positive := the_Matches.first_Index;        -- The first which may be it,
      High : Positive := the_Matches.last_Index + 1;     -- and one past the last.
   begin
      while Low < High
      loop
         declare
            Middle : constant Positive := Low + (High - Low) / 2;
         begin
            if the_Matches (Middle).Offset < From
            then   Low  := Middle + 1;
            else   High := Middle;
            end if;
         end;
      end loop;

      return Low;
   end first_at;



   function Position_of (Text : in String) return Position
   is
      use ada.Strings.fixed;

      Colon : constant Natural := Index (Text, ":");


      function Number (Digits_Of : in String) return Natural
      --
      -- Of the Digits, with blanks around them as may be, or zero where they are not all digits,
      -- or are too many.
      --
      is
         Digits_Only : constant String := trim (Digits_Of, ada.Strings.Both);
      begin
         if        Digits_Only'Length not in 1 .. 9
           or else (for some Each of Digits_Only => Each not in '0' .. '9')
         then
            return 0;
         end if;

         return Natural'Value (Digits_Only);
      end Number;

   begin
      if Colon = 0
      then
         return (Line   => Number (Text),
                 Column => 0);
      end if;

      declare
         Line   : constant Natural := Number (Text (Text'First .. Colon - 1));
         Column : constant Natural := Number (Text (Colon + 1 .. Text'Last));
      begin
         if        Line   = 0
           or else Column = 0
         then
            return (others => <>);
         end if;

         return (Line, Column);
      end;
   end Position_of;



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
