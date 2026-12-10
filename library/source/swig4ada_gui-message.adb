with
     GNAT.Regpat;


package body swig4ada_GUI.Message
is
   place_Pattern : constant GNAT.Regpat.Pattern_Matcher := GNAT.Regpat.compile ("^((.+?):([0-9]{1,9}|EOF)): ");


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


end swig4ada_GUI.Message;
