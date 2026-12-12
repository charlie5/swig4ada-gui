with
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps;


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
      Cursor : constant count_Maps.Cursor := To.Counts.find (Name);
   begin
      if count_Maps.has_Element (Cursor)
      then
         To.Counts.replace_Element (Cursor, count_Maps.Element (Cursor) + 1);
      else
         To.Counts.insert (Name, 1);
      end if;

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



   function Subprograms_in (Spec : in String) return Set
   is
      use ada.Strings.maps;

      Blanks  : constant Character_Set := to_Set (' ' & ada.Characters.latin_1.HT & ada.Characters.latin_1.CR);
      Opening : constant String        := "package ";
      Closing : constant String        := " is";

      Result  : Set      := (is_Known => True,
                             others   => <>);
      Unit    : unbounded_String;     -- The name of the package, once its line has come.
      First   : Positive := Spec'First;
      Last    : Natural;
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

            elsif Line = "private"
            then
               exit;

            else
               declare
                  Name : constant String := subprogram_Name (Line);
               begin
                  if Name /= ""
                  then
                     add (to_String (Unit) & "." & Name, To => Result);
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Result;
   end Subprograms_in;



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
      elsif Lost   = 0                  then   return Subprograms & ": " & Image (Gained) & " gained since the run before";
      elsif Gained = 0                  then   return Subprograms & ": " & Image (Lost)   & " lost since the run before, which the messages list";
      else                                     return Subprograms & ": " & Image (Gained) & " gained since the run before, and "
                                                                         & Image (Lost)   & " lost, which the messages list";
      end if;
   end Note;



   function lost_Messages (the_Change : in Change;   Most : in Positive := 100) return String
   is
      Prefix : constant String := "Lost since the run before: ";
      Result : unbounded_String;
      Listed : Natural := 0;
      Rest   : Natural := 0;     -- Those which are not listed.
   begin
      for Each of the_Change.Losses
      loop
         if Listed < Most
         then
            append (Result,   Prefix & to_String (Each.Name)
                            & (if    Each.Had = 1         then ""
                               elsif Each.Lost = Each.Had then ", all " & Image (Each.Had) & " of its overloads"
                               else                            ", " & Image (Each.Lost) & " of its " & Image (Each.Had) & " overloads")
                            & LF);
            Listed := Listed + 1;
         else
            Rest := Rest + Each.Lost;
         end if;
      end loop;

      if Rest > 0
      then
         append (Result, Prefix & Image (Rest) & " more, which are not listed." & LF);
      end if;

      return to_String (Result);
   end lost_Messages;


end swig4ada_GUI.Bound;
