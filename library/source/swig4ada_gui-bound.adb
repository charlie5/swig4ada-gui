with
     swig4ada_GUI.text_File,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps.constants;


package body swig4ada_GUI.Bound
is
   use
        ada.Strings.fixed,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;


   function Image (Count : in Natural) return String
   is (trim (Count'Image, ada.Strings.Left));


   function begins_with (Text : in String;   Prefix : in String) return Boolean
   is (         Text'Length >= Prefix'Length
       and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);



   procedure add (Name : in String;   To : in out Set)
   is
   begin
      Counts.add (Name, To => To.Counts);
      To.Total := To.Total + 1;
   end add;



   function subprogram_Name (Line : in String) return String
   --
   -- That which the Line declares, without its blanks, or "" when it does not begin a
   -- subprogram: 'overriding' may come ahead.
   --
   is
      function after (Prefix : in String) return String
      is (Line (Line'First + Prefix'Length .. Line'Last));

   begin
      if    begins_with (Line, "not overriding ") then   return subprogram_Name (trim (after ("not overriding "), ada.Strings.Left));
      elsif begins_with (Line, "overriding ")     then   return subprogram_Name (trim (after ("overriding "),     ada.Strings.Left));
      end if;

      for Kind of Filenames.Vector' (["function ", "procedure "])
      loop
         if begins_with (Line, Kind)
         then
            declare
               Rest : constant String  := trim (after (Kind), ada.Strings.Left);
               Last : constant Natural := Index (Rest, ada.Strings.maps.to_Set (" ;("));
            begin
               return (if Last = 0 then Rest else Rest (Rest'First .. Last - 1));
            end;
         end if;
      end loop;

      return "";
   end subprogram_Name;



   function is_Form (Declaration : in String) return Boolean
   --
   -- Whether the Declaration of a subprogram is of a form which takes or returns a string of
   -- Ada, which '-thicken' adds: 'standard.String', 'standard.Wide_String',
   -- 'standard.Wide_Wide_String', or an unbounded string ('standard.ada.Strings.Unbounded').
   --
   is
      use ada.Characters.handling;

      Lower : constant String := to_Lower (Declaration);
   begin
      for Each of Filenames.Vector' (["standard.string", "standard.wide_string", "standard.wide_wide_string"])
      loop
         declare
            First : Natural := Index (Lower, Each);
         begin
            while First /= 0
            loop
               declare
                  After : constant Positive := First + Each'Length;
               begin
                  if        After > Lower'Last
                    or else Lower (After) not in 'a' .. 'z' | '0' .. '9' | '_' | '.'     -- Not 'standard.String_s'.
                  then
                     return True;
                  end if;

                  First := Index (Lower, Each, From => After);
               end;
            end loop;
         end;
      end loop;

      return Index (Lower, "standard.ada.strings.") /= 0;
   end is_Form;



   function Declaration_from (Spec : in String;   First : in Positive) return String
   --
   -- The text of the declaration which begins at First in the Spec, to its ';', which is the
   -- first outside parentheses, as those of a subprogram's parameters are within them.
   --
   is
      Depth : Natural := 0;
   begin
      for Each in First .. Spec'Last
      loop
         case Spec (Each)
         is
            when '('    =>   Depth := Depth + 1;
            when ')'    =>   Depth := (if Depth = 0 then 0 else Depth - 1);
            when ';'    =>   if Depth = 0 then   return Spec (First .. Each);   end if;
            when others =>   null;
         end case;
      end loop;

      return Spec (First .. Spec'Last);
   end Declaration_from;



   generic
      with procedure take (Unit : in String;   Name : in String;   Line : in Positive);
   procedure for_each_Subprogram (Spec : in String);
   --
   -- Takes each subprogram which the visible part of the Spec declares, with the name of its
   -- package (the Unit), and the number of the Line which begins its declaration; but not
   -- those of a package within it, nor the forms which '-thicken' adds (Subprograms_in).

   procedure for_each_Subprogram (Spec : in String)
   is
      use ada.Strings.maps;

      Blanks  : constant Character_Set := to_Set (' ' & ada.Characters.latin_1.HT & ada.Characters.latin_1.CR);
      Opening : constant String        := "package ";
      Closing : constant String        := " is";

      Unit    : unbounded_String;     -- The name of the package, once its line has come.
      Inner   : Filenames.Vector;     -- The names of the packages within it which the line is within, the innermost last.
      First   : Positive := Spec'First;
      Last    : Natural;
      Number  : Positive := 1;        -- That of the line from First.
   begin
      while First <= Spec'Last
      loop
         Last := Index (Spec, [1 => LF], From => First);
         Last := (if Last = 0 then Spec'Last else Last - 1);

         declare
            Line : constant String := trim (Spec (First .. Last), Blanks, Blanks);
         begin
            if Unit = ""
            then
               if         Line'Length > Opening'Length + Closing'Length
                 and then begins_with (Line, Opening)
                 and then Line (Line'Last - Closing'Length + 1 .. Line'Last) = Closing
               then
                  Unit := to_unbounded_String (Line (Line'First + Opening'Length .. Line'Last - Closing'Length));
               end if;

            elsif         Line'Length > Opening'Length + Closing'Length     -- A package within it, as 'Text' and 'Forge' of '-thicken'.
                 and then begins_with (Line, Opening)
                 and then Line (Line'Last - Closing'Length + 1 .. Line'Last) = Closing
            then
               Inner.append (Line (Line'First + Opening'Length .. Line'Last - Closing'Length));

            elsif         not Inner.is_Empty
                 and then Line = "end " & Inner.last_Element & ";"
            then
               Inner.delete_Last;

            elsif not Inner.is_Empty
            then
               null;     -- Its private part too.

            elsif Line = "private"
            then
               exit;

            else
               declare
                  Name : constant String := subprogram_Name (Line);
               begin
                  if         Name /= ""
                    and then not is_Form (Declaration_from (Spec, First))
                  then
                     take (to_String (Unit), Name, Number);
                  end if;
               end;
            end if;
         end;

         First  := Last + 2;
         Number := Number + 1;
      end loop;
   end for_each_Subprogram;



   function Subprograms_in (Spec : in String) return Set
   is
      Result : Set := (is_Known => True,
                       others   => <>);


      procedure take (Unit : in String;   Name : in String;   Line : in Positive)
      is
         pragma Unreferenced (Line);
      begin
         if not begins_with (Name, "unbound_virtual_")     -- A place holder, which binds nothing.
         then
            add (Unit & "." & Name, To => Result);
         end if;
      end take;

      procedure take_all is new for_each_Subprogram (take);

   begin
      take_all (Spec);
      return Result;
   end Subprograms_in;



   function declared_At (Spec : in String;   Subprogram : in String) return Natural
   is
      use ada.Characters.handling;

      Result : Natural := 0;


      procedure take (Unit : in String;   Name : in String;   Line : in Positive)
      is
      begin
         if         Result = 0
           and then to_Lower (Unit & "." & Name) = to_Lower (Subprogram)     -- As Ada has it.
         then
            Result := Line;
         end if;
      end take;

      procedure take_all is new for_each_Subprogram (take);

   begin
      take_all (Spec);
      return Result;
   end declared_At;



   function spec_Name (Subprogram : in String) return String
   is
      use ada.Strings.maps;

      Dot : constant Natural := Index (Subprogram, ".", Going => ada.Strings.Backward);
   begin
      if Dot <= Subprogram'First
      then
         return "";
      end if;

      return   translate (translate (Subprogram (Subprogram'First .. Dot - 1), constants.lower_case_Map),
                          to_Mapping (".", "-"))
             & ".ads";
   end spec_Name;



   function Subprograms_of (Specs : in Filenames.Vector) return Set
   is
      Result : Set := (is_Known => True,
                       others   => <>);
   begin
      for Each of Specs
      loop
         declare
            Found : constant Set := Subprograms_in (text_File.load (Each));
         begin
            for Cursor in Found.Counts.iterate
            loop
               for Unused in 1 .. count_Maps.Element (Cursor)
               loop
                  add (count_Maps.Key (Cursor), To => Result);
               end loop;
            end loop;
         end;
      end loop;

      return Result;
   end Subprograms_of;



   function Image (of_Set : in Set) return String
   is
   begin
      return Counts.Image (of_Set.Counts);
   end Image;



   function to_Set (Image : in String) return Set
   is
      the_Counts : constant count_Maps.Map := Counts.Value (Image);
   begin
      return (is_Known => True,
              Counts   => the_Counts,
              Total    => Counts.Total (the_Counts));
   end to_Set;



   function compared (Now : in Set;   Before : in Set) return Change
   is
      function Count (Name : in String;   Of_Set : in Set) return Natural
      is (if Of_Set.Counts.contains (Name) then Of_Set.Counts (Name) else 0);

      Result : Change := (is_Compared => Before.is_Known,
                          Count       => Now.Total,
                          others      => <>);
   begin
      if not Before.is_Known
      then
         return Result;
      end if;

      for Cursor in Now.Counts.iterate
      loop
         declare
            Has : constant Positive := count_Maps.Element (Cursor);
            Had : constant Natural  := Count (count_Maps.Key (Cursor), Before);
         begin
            if Has > Had
            then
               Result.Gained := Result.Gained + Has - Had;
               Result.Gains.append (Gain' (Name   => to_unbounded_String (count_Maps.Key (Cursor)),
                                           Gained => Has - Had,
                                           Has    => Has));
            end if;
         end;
      end loop;

      for Cursor in Before.Counts.iterate
      loop
         declare
            Name : constant String   := count_Maps.Key (Cursor);
            Had  : constant Positive := count_Maps.Element (Cursor);
            Has  : constant Natural  := Count (Name, Now);
         begin
            if Had > Has
            then
               Result.Lost := Result.Lost + Had - Has;
               Result.Losses.append (Loss' (Name => to_unbounded_String (Name),
                                            Lost => Had - Has,
                                            Had  => Had));
            end if;
         end;
      end loop;

      return Result;
   end compared;



   function Note (the_Change : in Change) return String
   is
      Count       : constant Natural := the_Change.Count;
      Gained      : constant Natural := the_Change.Gained;
      Lost        : constant Natural := the_Change.Lost;

      Subprograms : constant String  := (if    Count = 0 then "no subprograms"
                                         elsif Count = 1 then "1 subprogram"
                                         else                 Image (Count) & " subprograms");
   begin
      if    not the_Change.is_Compared then   return Subprograms;
      elsif Gained = 0 and Lost = 0     then   return Subprograms & ", the same as the run before";
      elsif Lost   = 0                  then   return Subprograms & ": " & Image (Gained) & " gained since the run before, which the messages list";
      elsif Gained = 0                  then   return Subprograms & ": " & Image (Lost)   & " lost since the run before, which the messages list";
      else                                     return Subprograms & ": " & Image (Gained) & " gained since the run before, and "
                                                                         & Image (Lost)   & " lost, which the messages list";
      end if;
   end Note;



   lost_Prefix   : constant String := "Lost since the run before: ";
   gained_Prefix : constant String := "Gained since the run before: ";


   type Listing is
      record
         Name    : unbounded_String;
         Changed : Positive;     -- How many of its overloads were lost or gained,
         Of_All  : Positive;     -- of those which it had, or has.
      end record;

   package Listing_Vectors is new ada.Containers.Vectors (Positive, Listing);



   function Messages_of (the_Listing : in Listing_Vectors.Vector;   Prefix : in String;
                                                                     Most   : in Positive) return String
   is
      Result : unbounded_String;
      Listed : Natural := 0;
      Rest   : Natural := 0;     -- Those which are not listed.
   begin
      for Each of the_Listing
      loop
         if Listed < Most
         then
            append (Result,   Prefix & to_String (Each.Name)
                            & (if    Each.Of_All  = 1           then ""
                               elsif Each.Changed = Each.Of_All then ", all " & Image (Each.Of_All) & " of its overloads"
                               else                                  ", " & Image (Each.Changed) & " of its " & Image (Each.Of_All) & " overloads")
                            & LF);
            Listed := Listed + 1;
         else
            Rest := Rest + Each.Changed;
         end if;
      end loop;

      if Rest > 0
      then
         append (Result, Prefix & Image (Rest) & " more, which are not listed." & LF);
      end if;

      return to_String (Result);
   end Messages_of;



   function Name_of (Message : in String;   Prefix : in String) return String
   is
   begin
      if not begins_with (Message, Prefix)
      then
         return "";
      end if;

      declare
         Rest  : constant String  := Message (Message'First + Prefix'Length .. Message'Last);
         Comma : constant Natural := Index (Rest, ",");
         Name  : constant String  := (if Comma = 0 then Rest else Rest (Rest'First .. Comma - 1));
      begin
         return (if Index (Name, " ") /= 0 then "" else Name);     -- As how many more there are is of more words.
      end;
   end Name_of;



   function lost_Messages (the_Change : in Change;   Most : in Positive := 100) return String
   is
      the_Listing : Listing_Vectors.Vector;
   begin
      for Each of the_Change.Losses
      loop
         the_Listing.append (Listing' (Each.Name, Changed => Each.Lost, Of_All => Each.Had));
      end loop;

      return Messages_of (the_Listing, lost_Prefix, Most);
   end lost_Messages;



   function lost_Name (Message : in String) return String
   is (Name_of (Message, lost_Prefix));



   function gained_Messages (the_Change : in Change;   Most : in Positive := 100) return String
   is
      the_Listing : Listing_Vectors.Vector;
   begin
      for Each of the_Change.Gains
      loop
         the_Listing.append (Listing' (Each.Name, Changed => Each.Gained, Of_All => Each.Has));
      end loop;

      return Messages_of (the_Listing, gained_Prefix, Most);
   end gained_Messages;



   function gained_Name (Message : in String) return String
   is (Name_of (Message, gained_Prefix));



   function unprefixed (Name : in String) return String
   --
   -- Without the 'the_' which swig4ada puts ahead of a reserved word of Ada, or of a name
   -- which is another but for its case.
   --
   is (if begins_with (Name, "the_") and Name'Length > 4 then Name (Name'First + 4 .. Name'Last) else Name);



   function underscored (Name : in String) return String
   --
   -- Without the 'a' which swig4ada puts beside an underscore where Ada allows none: at the
   -- start ('a_lead'), at the end ('deflateInit_a') or after another ('FLAC_a_int32').
   --
   is
      Result : unbounded_String := to_unbounded_String (Name);
      Mark   : Natural;
   begin
      if begins_with (Name, "a_")
      then
         Delete (Result, 1, 1);
      end if;

      if         Length (Result) > 2
        and then Slice (Result, Length (Result) - 1, Length (Result)) = "_a"
      then
         Delete (Result, Length (Result), Length (Result));
      end if;

      loop
         Mark := Index (Result, "_a_");
         exit when Mark = 0;
         Delete (Result, Mark + 1, Mark + 1);
      end loop;

      return to_String (Result);
   end underscored;



   function cpp_Words (Name : in String) return Filenames.Vector
   is
      Result : Filenames.Vector;
   begin
      Filenames.add (Name,                            To => Result);
      Filenames.add (unprefixed  (Name),              To => Result);
      Filenames.add (underscored (Name),              To => Result);
      Filenames.add (underscored (unprefixed (Name)), To => Result);
      return Result;
   end cpp_Words;



   function cpp_Names (Name : in String) return Filenames.Vector
   is
      Dot : constant Natural := Index (Name, ".", Going => ada.Strings.Backward);
   begin
      if Dot = 0
      then
         return [];
      end if;

      declare
         Member : constant String  := Name (Dot + 1 .. Name'Last);
         Outer  : constant String  := Name (Name'First .. Dot - 1);
         Unit   : constant String  := Outer (Index (Outer, ".", Going => ada.Strings.Backward) + 1 .. Outer'Last);     -- The simple name of the package.
         Result :          Filenames.Vector;




         Members : Filenames.Vector;     -- What C++ may name the Member, best first.


         procedure add_Members (Name : in String)
         is
         begin
            for Each of cpp_Words (Name)
            loop
               Filenames.add (Each, To => Members);
            end loop;
         end add_Members;


         is_Constructor : constant Boolean := Member = "construct" or Member = "new_Item";


         procedure add (Scope : in String)
         is
            Colons : constant Natural := Index (Scope, "::", Going => ada.Strings.Backward);
            Class  : constant String  := Scope (Colons + (if Colons = 0 then Scope'First else 2) .. Scope'Last);
         begin
            if is_Constructor
            then
               Filenames.add (Scope & "::" & Class, To => Result);
            else
               for Each of Members
               loop
                  Filenames.add (Scope & "::" & Each, To => Result);
               end loop;
            end if;
         end add;


         function scoped (Unit : in String) return String
         --
         -- With each '_' as '::', as of the namespace or outer class which it is named after.
         --
         is
            Result : unbounded_String;
         begin
            for Each of Unit
            loop
               if Each = '_'
               then   append (Result, "::");
               else   append (Result, Each);
               end if;
            end loop;

            return to_String (Result);
         end scoped;

      begin
         if        Member = "destruct"
           or else Member = "destruct_0"
           or else Member = "delete"
           or else begins_with (Member, "unbound_virtual_")
           or else Member (Member'First) = '"'
         then
            return [];
         end if;

         add_Members (Member);

         if         begins_with (Member, "set_")     -- That which sets a member variable, which has a function of its own name too.
           and then Member'Length > 4
         then
            add_Members (Member (Member'First + 4 .. Member'Last));
         end if;

         if Unit = "Binding"
         then
            return Members;
         end if;

         declare
            Scopes : Filenames.Vector;     -- What C++ may name the class, best first.
         begin
            Filenames.add (Unit,                           To => Scopes);
            Filenames.add (underscored (unprefixed (Unit)), To => Scopes);     -- 'a_xmlEntity', of 'struct _xmlEntity'.

            if Index (Unit, "_") /= 0     -- Ada has no name which begins or ends with one, or has two together.
            then
               Filenames.add (scoped (Unit), To => Scopes);
            end if;

            for Each of Scopes
            loop
               add (Each);
            end loop;

            if is_Constructor     -- The class itself, as a constructor which C++ makes has no declaration.
            then
               for Each of Scopes
               loop
                  Filenames.add (Each, To => Result);
               end loop;
            end if;
         end;

         return Result;
      end;
   end cpp_Names;


end swig4ada_GUI.Bound;
