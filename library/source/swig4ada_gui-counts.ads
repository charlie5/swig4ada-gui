with
     ada.Containers.indefinite_ordered_Maps;


package swig4ada_GUI.Counts
--
-- How many there are of each thing, by its name, as of the warnings of a run or of the
-- subprograms of a binding, and their text, by which they are kept from one session of the
-- GUI to the next.
--
is
   package Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);


   procedure add (Name : in String;   To : in out Maps.Map);
   --
   -- One more of the Name.

   function Total (of_Counts : in Maps.Map) return Natural;


   function Image (of_Counts : in Maps.Map) return String;
   --
   -- A line for each name, in their order: how many there are, a tab and the name.

   function Value (Image : in String) return Maps.Map;
   --
   -- That of the Image, whose lines which are not so, as one of no tab or count, are passed
   -- over.


end swig4ada_GUI.Counts;
