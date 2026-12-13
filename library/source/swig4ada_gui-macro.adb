with
     ada.Characters.latin_1,
     ada.Strings.fixed;


package body swig4ada_GUI.Macro
is
   use
        ada.Strings.fixed,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;
   HT : constant Character := ada.Characters.latin_1.HT;
   CR : constant Character := ada.Characters.latin_1.CR;

   Most_Steps : constant := 10_000;     -- Of an expansion, so that no macro takes long.


   function is_Blank (Char : in Character) return Boolean
   is (Char in ' ' | HT | CR);


   function is_Name (Text : in String) return Boolean
   --
   -- Whether the Text is an identifier.
   --
   is (         Text /= ""
       and then Text (Text'First) not in '0' .. '9'
       and then (for all Char of Text => Header.is_Word (Char)));



   subtype Token_Vector is Token_Vectors.Vector;

   function Tokens_of (Text : in String;   Hide : in unbounded_String) return Token_Vector;
   procedure paste    (Tokens : in out Token_Vector);



   ---------------
   --- Definitions
   --

   procedure add (Text : in String;   To : in out Definitions)
   is
      First : Positive := Text'First;
      Last  : Natural;


      function next_Line return String
      --
      -- That which begins at the First, with those after which it goes on to by a '\' at its
      -- end, which is left out, and less any CR. The Last is moved to its end.
      --
      is
         Result : unbounded_String;
         Start  : Positive := First;
      begin
         loop
            Last := Index (Text, [1 => LF], From => Start);
            Last := (if Last = 0 then Text'Last else Last - 1);

            declare
               Line  : constant String  := Text (Start .. Last);
               Ended : Natural          := Line'Last;     -- Less any CR.
            begin
               while Ended >= Line'First and then Line (Ended) = CR
               loop
                  Ended := Ended - 1;
               end loop;

               if         Ended >= Line'First
                 and then Line (Ended) = '\'
                 and then Last < Text'Last
               then
                  append (Result, Line (Line'First .. Ended - 1) & ' ');
                  Start := Last + 2;
               else
                  append (Result, Line (Line'First .. Ended));
                  return to_String (Result);
               end if;
            end;
         end loop;
      end next_Line;

   begin
      while First <= Text'Last
      loop
         declare
            Line   : constant String := next_Line;
            Cursor :          Positive := Line'First;


            procedure skip_Blanks
            is
            begin
               while Cursor <= Line'Last and then is_Blank (Line (Cursor))
               loop
                  Cursor := Cursor + 1;
               end loop;
            end skip_Blanks;


            function next_Word return String
            is
               Start : constant Positive := Cursor;
            begin
               while Cursor <= Line'Last and then Header.is_Word (Line (Cursor))
               loop
                  Cursor := Cursor + 1;
               end loop;

               return Line (Start .. Cursor - 1);
            end next_Word;

         begin
            skip_Blanks;

            if         Cursor <= Line'Last
              and then Line (Cursor) = '#'
            then
               Cursor := Cursor + 1;
               skip_Blanks;

               declare
                  Directive : constant String := next_Word;
               begin
                  skip_Blanks;

                  declare
                     Name : constant String := next_Word;
                  begin
                     if not is_Name (Name)
                     then
                        null;

                     elsif Directive = "undef"
                     then
                        To.Map  .exclude (Name);
                        To.Names.exclude (Name);

                     elsif Directive = "define"
                       and then not To.Map.contains (Name)
                     then
                        declare
                           the_Definition : Definition;
                           Closing        : Natural := 0;     -- Of its parameters.
                        begin
                           if         Cursor <= Line'Last
                             and then Line (Cursor) = '('     -- With no blank ahead of it.
                           then
                              Closing := Index (Line, ")", From => Cursor);

                              declare
                                 Start : Positive := Cursor + 1;
                                 Comma : Natural;
                              begin
                                 the_Definition.is_Function := True;

                                 while         Closing /= 0
                                   and then Trim (Line (Cursor + 1 .. Closing - 1), ada.Strings.Both) /= ""
                                 loop
                                    Comma := Index (Line (Start .. Closing - 1), ",");

                                    the_Definition.Parameters.append (Trim (Line (Start .. (if Comma = 0 then Closing - 1 else Comma - 1)), ada.Strings.Both));
                                    exit when Comma = 0;
                                    Start := Comma + 1;
                                 end loop;
                              end;
                           end if;

                           if not (the_Definition.is_Function and Closing = 0)     -- Which has no end to its parameters.
                           then
                              Cursor                     := (if the_Definition.is_Function then Closing + 1 else Cursor);
                              the_Definition.Replacement := Tokens_of (Line (Cursor .. Line'Last), Hide => null_unbounded_String);

                              if not the_Definition.is_Function
                              then
                                 paste (the_Definition.Replacement);
                              end if;

                              To.Map  .insert (Name, the_Definition);
                              To.Names.insert (Name);
                           end if;
                        end;
                     end if;
                  end;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;
   end add;



   function is_Defined (Name : in String;   the_Definitions : in Definitions) return Boolean
   is (the_Definitions.Map.contains (Name));



   function defined_Names (the_Definitions : in Definitions) return Header.Name_Set
   is (the_Definitions.Names);



   --------------
   --- Expansion
   --

   package Argument_Vectors is new ada.Containers.Vectors (Positive, Token_Vector, "=" => Token_Vectors."=");



   function hides (Hide : in unbounded_String;   Name : in String) return Boolean
   --
   -- Whether the Hide of a token has the Name.
   --
   is (Index (Hide, " " & Name & " ") /= 0);



   function with_Hidden (Hide : in unbounded_String;   Name : in String) return unbounded_String
   --
   -- The Hide of a token, and the Name.
   --
   is (if    hides (Hide, Name) then Hide
       elsif Hide = ""          then to_unbounded_String (" " & Name & " ")
       else                          Hide & Name & " ");



   function union_of (Hide : in unbounded_String;   More : in unbounded_String) return unbounded_String
   --
   -- The Hide of a token, with the names of the More.
   --
   is
      Text   : constant String  := to_String (More);
      First  :          Positive := Text'First;
      Last   :          Natural;
      Result :          unbounded_String := Hide;
   begin
      if        Hide = More
        or else Hide = ""
      then
         return More;
      end if;

      while First <= Text'Last
      loop
         if Text (First) = ' '
         then
            First := First + 1;
         else
            Last   := Index (Text (First .. Text'Last), " ");
            Last   := (if Last = 0 then Text'Last else Last - 1);
            Result := with_Hidden (Result, Text (First .. Last));
            First  := Last + 1;
         end if;
      end loop;

      return Result;
   end union_of;



   function Tokens_of (Text : in String;   Hide : in unbounded_String) return Token_Vector
   is
      Result : Token_Vector;
      Cursor : Positive := Text'First;
      Start  : Positive;
   begin
      while Cursor <= Text'Last
      loop
         Start := Cursor;

         if is_Blank (Text (Cursor))
         then
            Cursor := Cursor + 1;

         else
            if Header.is_Word (Text (Cursor))
            then
               while Cursor <= Text'Last and then Header.is_Word (Text (Cursor))
               loop
                  Cursor := Cursor + 1;
               end loop;

            elsif Text (Cursor) in '"' | '''
            then
               declare
                  Quote : constant Character := Text (Cursor);
               begin
                  Cursor := Cursor + 1;

                  while Cursor <= Text'Last and then Text (Cursor) /= Quote
                  loop
                     Cursor := Cursor + (if Text (Cursor) = '\' then 2 else 1);
                  end loop;

                  Cursor := Integer'Min (Cursor, Text'Last) + 1;
               end;

            elsif         Cursor < Text'Last
              and then Text (Cursor .. Cursor + 1) = "##"
            then
               Cursor := Cursor + 2;

            else
               Cursor := Cursor + 1;
            end if;

            Result.append (Token' (Text => to_unbounded_String (Text (Start .. Cursor - 1)),
                                   Hide => Hide));
         end if;
      end loop;

      return Result;
   end Tokens_of;



   function hidden (Tokens : in Token_Vector;   Hide : in unbounded_String) return Token_Vector
   --
   -- The Tokens of a replacement, which the Hide hides.
   --
   is
      Result : Token_Vector := Tokens;
   begin
      for Each of Result
      loop
         Each.Hide := Hide;
      end loop;

      return Result;
   end hidden;



   procedure paste (Tokens : in out Token_Vector)
   --
   -- Joins the two tokens around each '##'.
   --
   is
      Each : Positive := 2;
   begin
      while Each < Tokens.last_Index
      loop
         if Tokens (Each).Text = "##"
         then
            Tokens.replace_Element (Each - 1, Token' (Text => Tokens (Each - 1).Text & Tokens (Each + 1).Text,
                                                      Hide => Tokens (Each - 1).Hide));
            Tokens.delete (Each, Count => 2);     -- So that of 'a ## b ## c' the next is at the same place.
         else
            Each := Each + 1;
         end if;
      end loop;
   end paste;



   procedure expand (Tokens : in out Token_Vector;   Map   : in     Definition_Maps.Map;
                                                     Steps : in out Natural)
   is
      Each : Positive := 1;


      function substituted (the_Definition : in Definition;   Arguments : in Argument_Vectors.Vector;
                                                               Hide      : in unbounded_String) return Token_Vector
      --
      -- The Replacement of the_Definition, with the Arguments in place of its parameters.
      --
      is
         Replacement : constant Token_Vector := hidden (the_Definition.Replacement, Hide);
         Result      :          Token_Vector;
         Next        :          Positive     := 1;


         function Parameter_of (Text : in String) return Natural
         --
         -- The number of the parameter which the Text is, else 0.
         --
         is
         begin
            for Number in the_Definition.Parameters.first_Index .. the_Definition.Parameters.last_Index
            loop
               if        the_Definition.Parameters (Number) = Text
                 or else (the_Definition.Parameters (Number) = "..." and then Text = "__VA_ARGS__")
               then
                  return Number;
               end if;
            end loop;

            return 0;
         end Parameter_of;


         function Argument (Number : in Positive) return Token_Vector
         is (if Number <= Natural (Arguments.Length) then Arguments (Number) else Token_Vectors.Empty_Vector);


         procedure add (Tokens : in Token_Vector)
         --
         -- Adds the Tokens, of an argument, which come from the macro too.
         --
         is
         begin
            for Each of Tokens
            loop
               declare
                  This : Token := Each;
               begin
                  This.Hide := union_of (This.Hide, Hide);
                  Result.append (This);
               end;
            end loop;
         end add;

      begin
         while Next <= Replacement.last_Index
         loop
            declare
               Text   : constant String  := to_String (Replacement (Next).Text);
               Number : constant Natural := Parameter_of (Text);
            begin
               if         Text = "#"
                 and then Next < Replacement.last_Index
                 and then Parameter_of (to_String (Replacement (Next + 1).Text)) /= 0
               then
                  declare
                     Quoted : unbounded_String;
                  begin
                     for Each of Argument (Parameter_of (to_String (Replacement (Next + 1).Text)))
                     loop
                        append (Quoted, (if Quoted = "" then "" else " ") & Each.Text);
                     end loop;

                     Result.append (Token' (Text => '"' & Quoted & '"',
                                            Hide => Hide));
                     Next := Next + 2;
                  end;

               elsif Number /= 0
               then
                  if        (Next > 1                      and then Replacement (Next - 1).Text = "##")
                    or else (Next < Replacement.last_Index and then Replacement (Next + 1).Text = "##")
                  then
                     if Argument (Number).is_Empty
                     then
                        Result.append (Token' (Text => null_unbounded_String,
                                               Hide => Hide));
                     else
                        add (Argument (Number));
                     end if;
                  else
                     declare
                        Full : Token_Vector := Argument (Number);     -- Expanded.
                     begin
                        expand (Full, Map, Steps);
                        add (Full);
                     end;
                  end if;

                  Next := Next + 1;

               else
                  Result.append (Replacement (Next));
                  Next := Next + 1;
               end if;
            end;
         end loop;

         paste (Result);
         return Result;
      end substituted;


      procedure replace (First, Last : in Positive;   By : in Token_Vector)
      is
      begin
         Tokens.delete (First, Count => ada.Containers.Count_Type (Last - First + 1));
         Tokens.insert (Before => First, New_Item => By);
      end replace;

   begin
      while         Each  <= Tokens.last_Index
        and then Steps > 0
      loop
         Steps := Steps - 1;

         declare
            Name  : constant String                 := to_String (Tokens (Each).Text);
            Found : constant Definition_Maps.Cursor := (if is_Name (Name) then Map.find (Name) else Definition_Maps.No_Element);
         begin
            if        not Definition_Maps.has_Element (Found)
              or else hides (Tokens (Each).Hide, Name)
            then
               Each := Each + 1;

            else
               declare
                  the_Definition : Definition renames Map.constant_Reference (Found);
                  Hide           : constant unbounded_String := with_Hidden (Tokens (Each).Hide, Name);
               begin
                  if not the_Definition.is_Function
                  then
                     declare
                        Replacement : constant Token_Vector := hidden (the_Definition.Replacement, Hide);
                     begin
                        replace (Each, Each, By => Replacement);     -- And it is read again, from where it was.
                     end;

                  elsif         Each < Tokens.last_Index
                    and then Tokens (Each + 1).Text = "("
                  then
                     declare
                        Arguments : Argument_Vectors.Vector;
                        Argument  : Token_Vector;
                        Depth     : Natural := 0;
                        Closing   : Natural := 0;
                     begin
                        for Next in Each + 2 .. Tokens.last_Index
                        loop
                           declare
                              Text : constant String := to_String (Tokens (Next).Text);
                           begin
                              if         Depth = 0
                                and then Text in ")" | ","
                              then
                                 Arguments.append (Argument);
                                 Argument.clear;

                                 if Text = ")"
                                 then
                                    Closing := Next;
                                    exit;
                                 end if;
                              else
                                 Depth := (if    Text = "(" then Depth + 1
                                           elsif Text = ")" then Depth - 1
                                           else                  Depth);
                                 Argument.append (Tokens (Next));
                              end if;
                           end;
                        end loop;

                        if Closing = 0
                        then
                           Each := Each + 1;
                        else
                           if         not the_Definition.Parameters.is_Empty
                             and then the_Definition.Parameters.last_Element = "..."
                           then
                              while Natural (Arguments.Length) > Natural (the_Definition.Parameters.Length)     -- Into '__VA_ARGS__', with their commas.
                              loop
                                 declare
                                    Rest : constant Token_Vector := Arguments.last_Element;
                                 begin
                                    Arguments.delete_Last;

                                    declare
                                       Joined : Token_Vector := Arguments.last_Element;
                                    begin
                                       Joined.append (Token' (Text => to_unbounded_String (","),
                                                              Hide => Hide));
                                       Joined.append (Rest);
                                       Arguments.replace_Element (Arguments.last_Index, Joined);
                                    end;
                                 end;
                              end loop;
                           end if;

                           replace (Each, Closing, By => substituted (the_Definition, Arguments, Hide));
                        end if;
                     end;

                  else
                     Each := Each + 1;     -- Of a function, but not called.
                  end if;
               end;
            end if;
         end;
      end loop;
   end expand;



   function expansion_of (Name : in String;   the_Definitions : in Definitions) return Token_Vector
   --
   -- The tokens which the Name becomes, but those which an empty parameter leaves.
   --
   is
      Tokens : Token_Vector := Tokens_of (Name, Hide => null_unbounded_String);
      Steps  : Natural      := Most_Steps;
      Result : Token_Vector;
   begin
      expand (Tokens, the_Definitions.Map, Steps);

      for Each of Tokens
      loop
         if Each.Text /= ""
         then
            Result.append (Each);
         end if;
      end loop;

      return Result;
   end expansion_of;



   function expanded (Name : in String;   the_Definitions : in Definitions) return String
   is
      Result : unbounded_String;
   begin
      for Each of expansion_of (Name, the_Definitions)
      loop
         append (Result, (if Result = "" then "" else " ") & Each.Text);
      end loop;

      return to_String (Result);
   end expanded;



   function renamed (Name : in String;   the_Definitions : in Definitions) return String
   is
   begin
      if        not is_Name (Name)
        or else not the_Definitions.Map.contains (Name)     -- One of parameters is not expanded, as it is not called, so it is itself, which is refused below.
      then
         return "";
      end if;

      declare
         Tokens : constant Token_Vector := expansion_of (Name, the_Definitions);
         First  : constant String       := (if Tokens.is_Empty then "" else to_String (Tokens.first_Element.Text));
      begin
         return (if         Natural (Tokens.Length) = 1
                   and then is_Name (First)
                   and then First /= Name
                 then First
                 else "");
      end;
   end renamed;



   function Renamings (the_Definitions : in Definitions) return Name_Maps.Map
   is
      Result : Name_Maps.Map;
   begin
      for Each in the_Definitions.Map.Iterate
      loop
         declare
            Name     : constant String := Definition_Maps.Key (Each);
            new_Name : constant String := renamed (Name, the_Definitions);
         begin
            if new_Name /= ""
            then
               Result.insert (Name, new_Name);
            end if;
         end;
      end loop;

      return Result;
   end Renamings;


end swig4ada_GUI.Macro;
