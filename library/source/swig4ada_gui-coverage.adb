with
     swig4ada_GUI.Bound,
     swig4ada_GUI.Message,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Coverage
is
   use
        ada.Strings.fixed,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;
   HT : constant Character := ada.Characters.latin_1.HT;


   function begins_with (Text : in String;   Prefix : in String) return Boolean
   is (         Text'Length >= Prefix'Length
       and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);


   function ends_with (Text : in String;   Suffix : in String) return Boolean
   is (         Text'Length >= Suffix'Length
       and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);


   function last_Part (Name : in String) return String
   is
      Colons : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
   begin
      return (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));
   end last_Part;


   function Image (Count : in Natural) return String
   is (Trim (Count'Image, ada.Strings.Left));



   -----------
   --- Binding
   --

   procedure read_Calls (Wrapper : in String;   Result : in out Binding)
   --
   -- Each name, with its scopes, which the Wrapper has ahead of a '(', as where it calls a
   -- function, but that of a member, and outside comments and strings.
   --
   is
      Cursor : Positive := Wrapper'First;


      procedure skip_to (Ending : in String)
      --
      -- Moves the Cursor past the next Ending, else to the end.
      --
      is
         Found : constant Natural := Index (Wrapper, Ending, From => Cursor);
      begin
         Cursor := (if Found = 0 then Wrapper'Last + 1 else Found + Ending'Length);
      end skip_to;

   begin
      while Cursor <= Wrapper'Last
      loop
         if    Cursor < Wrapper'Last and then Wrapper (Cursor .. Cursor + 1) = "/*"
         then
            skip_to ("*/");

         elsif Cursor < Wrapper'Last and then Wrapper (Cursor .. Cursor + 1) = "//"
         then
            skip_to ([1 => LF]);

         elsif Wrapper (Cursor) in '"' | '''
         then
            declare
               Quote : constant Character := Wrapper (Cursor);
            begin
               Cursor := Cursor + 1;

               while         Cursor <= Wrapper'Last
                 and then Wrapper (Cursor) not in Quote | LF     -- As of an apostrophe in an '#error'.
               loop
                  Cursor := Cursor + (if Wrapper (Cursor) = '\' then 2 else 1);
               end loop;

               Cursor := Cursor + 1;
            end;

         elsif Header.is_Word (Wrapper (Cursor))     -- The start of one, as the Cursor is moved past each.
         then
            declare
               First : constant Positive := Cursor;
               After :          Positive;
            begin
               loop
                  while Cursor <= Wrapper'Last and then Header.is_Word (Wrapper (Cursor))
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  exit when not (         Cursor + 2 <= Wrapper'Last
                                 and then Wrapper (Cursor .. Cursor + 1) = "::");
                  Cursor := Cursor + 2;
               end loop;

               After := Cursor;

               while After <= Wrapper'Last and then Wrapper (After) in ' ' | HT
               loop
                  After := After + 1;
               end loop;

               if         After <= Wrapper'Last
                 and then Wrapper (After) = '('
                 and then not (First > Wrapper'First     and then Wrapper (First - 1)             = '.')      -- A member, as 'arg1->scale (', which
                 and then not (First > Wrapper'First + 1 and then Wrapper (First - 2 .. First - 1) = "->")     -- may have the name of a function.
               then
                  declare
                     Name  : String renames Wrapper (First .. Cursor - 1);
                     Colon : Natural := Index (Name, "::");
                  begin
                     Result.Called.include (Name);

                     while Colon /= 0
                     loop
                        Result.Suffixes.include (Name (Colon + 2 .. Name'Last));
                        Colon := Index (Name, "::", From => Colon + 2);
                     end loop;
                  end;
               end if;
            end;
         else
            Cursor := Cursor + 1;
         end if;
      end loop;
   end read_Calls;



   function untagged (Symbol : in String) return String
   --
   -- The Symbol of a variable less its ABI tags, as Symbol_of has it: '_ZN3geo5titleE' of
   -- '_ZN3geo5titleB5cxx11E', and 'title' of '_Z5titleB5cxx11', as g++ tags a variable whose
   -- type has a tag ('std::string', of '[abi:cxx11]'), though it is of no scope, and so mangles
   -- its name, which it else does not. Any other symbol is as it is.
   --
   is
      Result  : unbounded_String;      -- Its names, each after its length.
      Name    : unbounded_String;      -- The last of them.
      Parts   : Natural := 0;
      has_Tag : Boolean := False;
      Here    : Positive;
      Nested  : Boolean;


      function Number return Natural
      --
      -- That of the digits at Here, which it goes past; 0 where there are none.
      --
      is
         Value : Natural := 0;
      begin
         while         Here <= Symbol'Last
           and then Symbol (Here) in '0' .. '9'
           and then Value < 10_000
         loop
            Value := Value * 10 + Character'Pos (Symbol (Here)) - Character'Pos ('0');
            Here  := Here + 1;
         end loop;

         return Value;
      end Number;

   begin
      if        Symbol'Length < 4
        or else Symbol (Symbol'First .. Symbol'First + 1) /= "_Z"
      then
         return Symbol;
      end if;

      Here   := Symbol'First + 2;
      Nested := Symbol (Here) = 'N';
      Here   := (if Nested then Here + 1 else Here);

      while         Here <= Symbol'Last
        and then not (Nested and then Here = Symbol'Last and then Symbol (Here) = 'E')
      loop
         declare
            is_Tag : constant Boolean := Symbol (Here) = 'B';
            Length :          Natural;
         begin
            if        Symbol (Here) not in '1' .. '9'
              and then not is_Tag
            then
               return Symbol;     -- As of a function's parameters, or a template's arguments.
            end if;

            Here   := (if is_Tag then Here + 1 else Here);
            Length := Number;

            if        Length = 0
              or else Here + Length - 1 > Symbol'Last
            then
               return Symbol;
            end if;

            if is_Tag
            then
               has_Tag := True;
            else
               Name  := to_unbounded_String (Symbol (Here .. Here + Length - 1));
               Parts := Parts + 1;
               append (Result, Image (Length) & Name);
            end if;

            Here := Here + Length;
         end;
      end loop;

      if        not has_Tag
        or else Parts = 0
      then
         return Symbol;

      elsif Nested
      then
         return (if Here > Symbol'Last then Symbol                          -- With no 'E'.
                                       else "_ZN" & to_String (Result) & "E");

      elsif Parts = 1
      then
         return to_String (Name);
      else
         return Symbol;
      end if;
   end untagged;



   function less_Comments (Spec : in String) return String
   --
   -- The Spec with each comment blanked, to the end of its line, but not a '--' within a string
   -- or a character: with '-comments' or '-doxygen', swig4ada writes the comments of a header
   -- ahead of a declaration, and within an enumeration, after its '(' and between its literals,
   -- where one may have a ',' or a ')' ('type xmlBufferAllocationScheme is (--  double each time
   -- one need to grow'), or the words of a declaration.
   --
   is
   begin
      return Result : String := Spec
      do
         declare
            in_String : Boolean := False;
            Each      : Natural := Result'First;
         begin
            while Each <= Result'Last
            loop
               case Result (Each)
               is
                  when LF  =>   in_String := False;
                  when '"' =>   in_String := not in_String;

                  when ''' =>
                     if         not in_String
                       and then Each + 2 <= Result'Last
                       and then Result (Each + 2) = '''     -- A character, as '"'.
                     then
                        Each := Each + 2;
                     end if;

                  when '-' =>
                     if         not in_String
                       and then Each < Result'Last
                       and then Result (Each + 1) = '-'
                     then
                        while Each <= Result'Last and then Result (Each) /= LF
                        loop
                           Result (Each) := ' ';
                           Each          := Each + 1;
                        end loop;

                        Each := Each - 1;     -- Its line end, if any, comes next.
                     end if;

                  when others =>
                     null;
               end case;

               Each := Each + 1;
            end loop;
         end;
      end return;
   end less_Comments;



   procedure read_Spec (Spec : in String;   Result : in out Binding)
   --
   -- The symbol of each 'pragma Import' of the Spec, which may take more than a line, or of
   -- each import by an aspect ('with Import, Convention => CPP, External_Name => "x";'), and the
   -- names of the constants which it declares, a line each, as 'FANN_ERRSTR_MAX : constant
   -- := 128;', and the literals of each enumeration, as of one with no name, whose literals
   -- are constants to the header: 'type anonymous_enum_1 is (   GMP_ERROR_NONE,', and those of
   -- the lines after it, up to its ')'. Its comments are blanked already (less_Comments).
   --
   is
      Lower  : constant String := ada.Characters.handling.to_Lower (Spec);
      Found  : Natural         := Spec'First;     -- A pragma, or an aspect.
      First  : Positive        := Spec'First;
      Last   : Natural;
   begin
      loop
         declare
            Pragma_At : constant Natural := Index (Lower, "pragma import", From => First);
            Aspect_At : constant Natural := Index (Lower, "external_name", From => First);
            Start     :          Natural;
         begin
            Found := (if    Pragma_At = 0 then Aspect_At
                      elsif Aspect_At = 0 then Pragma_At
                      else                     Natural'Min (Pragma_At, Aspect_At));
            exit when Found = 0;

            Start := Index (Lower (Spec'First .. Found), ";", Going => ada.Strings.Backward);     -- The end of the declaration ahead.
            Start := (if Start = 0 then Spec'First else Start);

            if         Found = Aspect_At
              and then Index (Lower (Start .. Found), "import") = 0     -- An export, which swig4ada does not write.
            then
               First := Found + 1;
            else
               First := Found;
               Last  := Index (Lower, ";", From => First);
               exit when Last = 0;

               declare
                  Closing : constant Natural := Index (Spec (First .. Last), """", Going => ada.Strings.Backward);
                  Opening : constant Natural := (if Closing = 0 then 0
                                                                else Index (Spec (First .. Closing - 1), """", Going => ada.Strings.Backward));
               begin
                  if Opening /= 0
                  then
                     Result.Symbols.include (Spec (Opening + 1 .. Closing - 1));
                     Result.Symbols.include (untagged (Spec (Opening + 1 .. Closing - 1)));     -- As g++ tags that of a 'std::string'.
                  end if;
               end;

               First := Last + 1;
            end if;
         end;
      end loop;

      First := Spec'First;

      while First <= Spec'Last
      loop
         Last := Index (Spec, [1 => LF], From => First);
         Last := (if Last = 0 then Spec'Last else Last - 1);

         declare
            Line  : constant String  := Trim (Spec (First .. Last), ada.Strings.Both);
            Colon : constant Natural := Index (Line, " : ");
            Rest  : constant String  := (if Colon = 0 then "" else Line (Colon + 3 .. Line'Last));
            Is_At : constant Natural := Index (Lower (First .. Last), " is (");     -- Of an enumeration.
         begin
            if         Colon > Line'First
              and then (begins_with (Rest, "constant") or else begins_with (Rest, "aliased constant"))
            then
               for Each of Bound.cpp_Words (Line (Line'First .. Colon - 1))
               loop
                  Result.Constants.include (Each);
               end loop;

            elsif      Is_At /= 0
              and then begins_with (ada.Characters.handling.to_Lower (Line), "type ")
            then
               declare
                  Blanks  : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set (" " & HT & LF & ada.Characters.latin_1.CR);
                  Closing : constant Natural                        := Index (Spec, ")", From => Is_At);
                  Start   :          Positive                       := Is_At + 5;     -- After its '('.
                  Comma   :          Natural;
               begin
                  while Start < Closing
                  loop
                     Comma := Index (Spec (Start .. Closing - 1), ",");

                     for Each of Bound.cpp_Words (Trim (Spec (Start .. (if Comma = 0 then Closing - 1 else Comma - 1)), Blanks, Blanks))
                     loop
                        Result.Constants.include (Each);
                     end loop;

                     exit when Comma = 0;
                     Start := Comma + 1;
                  end loop;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;
   end read_Spec;



   function to_Binding (Wrapper : in String;   Specs : in Filenames.Vector) return Binding
   is
      Result : Binding;
   begin
      read_Calls (Wrapper, Result);

      for Each of Specs
      loop
         read_Spec (less_Comments (Each), Result);
      end loop;

      return Result;
   end to_Binding;



   function Symbol_of (Name : in String) return String
   --
   -- That of a variable of the Name, with its scopes, as C++ mangles it: '_ZN3geo5countE' of
   -- 'geo::count', but 'count' of no scope.
   --
   is
      Result : unbounded_String := to_unbounded_String ("_ZN");
      First  : Positive         := Name'First;
      Colon  : Natural;
   begin
      if Index (Name, "::") = 0
      then
         return Name;
      end if;

      loop
         Colon := Index (Name, "::", From => First);

         declare
            Part : constant String := Name (First .. (if Colon = 0 then Name'Last else Colon - 1));
         begin
            append (Result, Image (Part'Length) & Part);
         end;

         exit when Colon = 0;
         First := Colon + 2;
      end loop;

      return to_String (Result) & "E";
   end Symbol_of;



   function is_Bound (the_Binding : in Binding;   Name : in String;
                                                  Kind : in Declaration.Kind) return Boolean
   is
      use Declaration;
   begin
      case Kind
      is
         when Functions =>
            return         the_Binding.Called.contains (Name)
                   or else (Index (Name, "::") /= 0 and then the_Binding.Suffixes.contains (Name));

         when Variables | Constants =>
            return         the_Binding.Symbols  .contains (Symbol_of (Name))
                   or else the_Binding.Symbols  .contains (last_Part (Name))     -- As of 'extern "C"' within a namespace.
                   or else the_Binding.Constants.contains (last_Part (Name));

         when Structures | Enumerations =>
            return True;
      end case;
   end is_Bound;



   ------------
   --- Unbounds
   --

   function names (Named : in String;   Name : in String) return Boolean
   --
   -- Whether a directive which names Named acts on what Declaration names Name.
   --
   is
   begin
      return         Named = Name
             or else ends_with (Name,  "::" & Named)
             or else ends_with (Named, "::" & Name);
   end names;



   function Directive_at (Text : in String;   Number : in Positive) return String
   --
   -- As ''#ifdef _WIN32' of line 3': the line of the Number of the Text, less its blanks around.
   --
   is
      First : Positive := Text'First;
      Last  : Natural;
   begin
      for Each in 2 .. Number
      loop
         First := Index (Text, [1 => LF], From => First) + 1;
      end loop;

      Last := Index (Text, [1 => LF], From => First);
      Last := (if Last = 0 then Text'Last else Last - 1);

      return "'" & Trim (Text (First .. Last), ada.Strings.maps.to_Set (" " & HT & ada.Characters.latin_1.CR),
                                               ada.Strings.maps.to_Set (" " & HT & ada.Characters.latin_1.CR))
           & "' of line" & Number'Image;
   end Directive_at;



   function Unbound_in (Header      : in String;
                        Text        : in String;
                        Content     : in Declaration.Content;
                        the_Uses    : in Declaration.Use_Vector;
                        Doubtful    : in swig4ada_GUI.Header.Unseen_Lines;
                        Messages    : in told_Vectors.Vector;
                        Directives  : in Directive.named_Vectors.Vector;
                        Renamings   : in Macro.Name_Maps.Map;
                        the_Binding : in Binding) return Unbound_Vectors.Vector
   is
      use Declaration,
          Directive;


      function Seen_as (Name : in String) return String
      --
      -- The name which swig4ada sees in place of the Name, where a macro renames its last part.
      --
      is
         Last : constant String := last_Part (Name);
      begin
         return (if Renamings.contains (Last) then Name (Name'First .. Name'Last - Last'Length) & Renamings (Last)
                                              else Name);
      end Seen_as;


      Result : Unbound_Vectors.Vector;
   begin
      for Kind in Functions .. Constants
      loop
         for Declared of Content.Names (Kind)
         loop
            declare
               Name : constant String := (if Kind = Constants then Declared     -- Which is itself a macro, as '#define LIMIT MAX', which is bound by its own name.
                                                              else Seen_as (Declared));
            begin
               if not is_Bound (the_Binding, Name, Kind)
               then
                  declare
                     Acted   : Boolean := False;     -- By a directive.
                     Renamed : Boolean := False;
                  begin
                     for Each of Directives
                     loop
                        if         Each.Kind in Ignore | Rename | Warnfilter
                          and then names (to_String (Each.Name), Name)
                        then
                           Acted   := True;
                           Renamed := Renamed or Each.Kind = Rename;
                        end if;
                     end loop;

                     if not (Renamed and Kind = Constants)
                     then
                        declare
                           Lines    : constant line_Vectors.Vector := declaring_Lines (Declared, the_Uses);
                           Defined  : constant Natural             := (if Lines.is_Empty then defined_At (Declared, Positive'Last, Text) else 0);
                           the_Line : constant Natural             := (if not Lines.is_Empty then Lines.first_Element else Defined);
                           This     : Unbound := (Header => to_unbounded_String (Header),
                                                  Name   => to_unbounded_String (Declared),
                                                  Line   => Natural'Max (the_Line, 1),
                                                  others => <>);
                        begin
                           if Acted
                           then
                              This.Why := by_Directive;
                           else
                              for Each of Messages
                              loop
                                 declare
                                    Begun : constant Natural := begun_At (Each.Line, the_Uses);     -- As SWIG tells of a declaration at the line which it ends at.
                                 begin
                                    if        (Begun /= 0 and then Lines.contains (Begun))
                                      or else Each.Line = the_Line     -- Of a macro.
                                    then
                                       This.Why     := by_Message;
                                       This.Message := Each;
                                       exit;
                                    end if;
                                 end;
                              end loop;

                              if         This.Why = Untold
                                and then Doubtful (This.Line).Part /= 0
                              then
                                 This.Why  := by_Condition;
                                 This.Part := to_unbounded_String (Directive_at (Text, Doubtful (This.Line).Part));

                                 if Doubtful (This.Line).Opened /= Doubtful (This.Line).Part
                                 then
                                    This.Opened := to_unbounded_String (Directive_at (Text, Doubtful (This.Line).Opened));
                                 end if;
                              end if;
                           end if;

                           Result.append (This);
                        end;
                     end if;
                  end;
               end if;
            end;
         end loop;
      end loop;

      return Result;
   end Unbound_in;



   function checked_Count (Content : in Declaration.Content) return Natural
   is
      use Declaration;
   begin
      return   Natural (Content.Names (Functions).Length)
             + Natural (Content.Names (Variables).Length)
             + Natural (Content.Names (Constants).Length);
   end checked_Count;



   ----------
   --- Report
   --

   Unbound_Text : constant String := " is not bound";


   function Label_of (the_Message : in Told) return String
   --
   -- What the message is, as 'Warning 861', less its place and what it says.
   --
   is
      Text      : constant String        := to_String (the_Message.Text);
      the_Place : constant Message.Place := Message.Place_of (Text);
      Rest      : constant String        := Trim (Text (Text'First + the_Place.Length .. Text'Last),
                                                     Left  => ada.Strings.maps.to_Set (": "),
                                                     Right => ada.Strings.maps.Null_Set);
      Colon     : constant Natural       := Index (Rest, ":");
      Kind      : constant String        := (if Colon = 0 then "" else Rest (Rest'First .. Colon - 1));
   begin
      return (if begins_with (Kind, "Warning ") or else begins_with (Kind, "Error") then Kind
                                                                                   else "message");
   end Label_of;



   function Report (Unbounds : in Unbound_Vectors.Vector;   Checked : in Natural;
                                                            Most    : in Positive := 100) return String
   is
      Result : unbounded_String;
      Counts : array (Reason) of Natural := [others => 0];
      Listed : Natural                   := 0;
      Parts  : Filenames.Vector;     -- Of the count, each which is not none.
   begin
      if Unbounds.is_Empty
      then
         return "";
      end if;

      for Each of Unbounds
      loop
         Counts (Each.Why) := Counts (Each.Why) + 1;

         if         Each.Why /= by_Directive
           and then Listed   <  Most
         then
            Listed := Listed + 1;
            append (Result,   to_String (Each.Header) & ":" & Image (Each.Line) & ": " & to_String (Each.Name) & Unbound_Text
                            & (case Each.Why
                               is
                                  when by_Message   =>   ", as the run's " & Label_of (Each.Message)
                                                       & (if Each.Message.Line = Each.Line then "" else " at line" & Each.Message.Line'Image)
                                                       & " tells.",
                                  when by_Condition =>   ": it is within a part which swig4ada may not see, that of " & to_String (Each.Part)
                                                       & (if Each.Opened = "" then "" else ", after " & to_String (Each.Opened))
                                                       & ".",
                                  when others       =>   ", though nothing tells why.")
                            & LF);
         end if;
      end loop;

      if Counts (by_Directive) /= 0 then Parts.append (Image (Counts (by_Directive)) & " which its directives leave out"); end if;

      if Counts (by_Message) /= 0
      then
         Parts.append (Image (Counts (by_Message)) & (if Counts (by_Message) = 1 then " whose declaration a message of the run is about"
                                                                                else " whose declarations a message of the run is about"));
      end if;

      if Counts (by_Condition) /= 0
      then
         Parts.append (Image (Counts (by_Condition)) & (if Counts (by_Condition) = 1 then " within a part which swig4ada may not see"
                                                                                    else " within parts which swig4ada may not see"));
      end if;

      if Counts (Untold) /= 0 then Parts.append (Image (Counts (Untold)) & " of which nothing tells"); end if;

      append (Result,   "The binding lacks " & Image (Natural (Unbounds.Length)) & " of the " & Image (Checked)
                      & " functions, variables and constants which the headers that the file binds declare: ");

      for Each in Parts.first_Index .. Parts.last_Index
      loop
         append (Result,   (if    Each = Parts.first_Index then ""
                            elsif Each = Parts.last_Index  then ", and "
                            else                                ", ")
                         & Parts (Each));
      end loop;

      append (Result, ".");

      if Listed < Natural (Unbounds.Length) - Counts (by_Directive)
      then
         append (Result, " The first" & Listed'Image & " of those which no directive leaves out are listed.");
      end if;

      return to_String (Result) & LF;
   end Report;



   function Note (Unbounds : in Unbound_Vectors.Vector;   Checked : in Natural) return String
   is
   begin
      if Checked = 0
      then
         return "";

      elsif Unbounds.is_Empty
      then
         return "The binding has all the " & Image (Checked) & " functions, variables and constants which its headers declare.";

      else
         return   "The binding lacks " & Image (Natural (Unbounds.Length)) & " of the " & Image (Checked)
                & " functions, variables and constants which its headers declare.";
      end if;
   end Note;



   function unbound_Name (Message : in String) return String
   is
      Marker : constant Natural := Index (Message, Unbound_Text);
      Rest   : String  renames Message (Message'First .. Marker - 1);     -- Empty, where it has none.
      Colon  : constant Natural := Index (Rest, ": ", Going => ada.Strings.Backward);
   begin
      if        Colon = 0
        or else Index (Rest (Colon + 2 .. Rest'Last), " ") /= 0
      then
         return "";
      end if;

      return Rest (Colon + 2 .. Rest'Last);
   end unbound_Name;


end swig4ada_GUI.Coverage;
